import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'page_fonts.dart';
import 'riwaya.dart';

/// بيانات القارئ التي تُحفظ في حسابه: الإعدادات، ومواضع القراءة، والعلامات
/// المرجعية، والكلمات المعلّمة.
///
/// تُمثَّل قيمًا مفردة، فلكل علامة ولكل كلمة مفتاحها (`bookmarks|12`)،
/// ليُدمج ما أُضيف على جهازين معًا دون أن يمحو أحدهما الآخر.
typedef ReaderData = Map<String, Object>;

const _boolKeys = {'show_usul', 'keep_screen_on', 'separate_progress'};
const _themeModes = {'light', 'dark', 'system'};
const _maps = {'bookmarks', 'word_marks'};

final _riwayaNames = {for (final r in RiwayaId.values) r.name};
final _prefixes = ['', for (final n in _riwayaNames) '${n}_'];
final _progressKey = RegExp(
  '^(${_prefixes.join('|')})(last_page|last_read_at|surah_page_\\d+)\$',
);
final _entryKey = RegExp(
  '^((?:${_prefixes.join('|')})bookmarks|word_marks)\\|(.+)\$',
);

/// المفتاح معروف في هذه النسخة، وقيمته صالحة.
bool _valid(String key, Object? value) {
  if (_boolKeys.contains(key)) return value is bool;
  if (key == 'theme_mode') return _themeModes.contains(value);
  if (key == 'riwaya') return _riwayaNames.contains(value);
  if (key == 'chosen_riwayat') {
    return value is List && value.isNotEmpty && value.every((v) => v is String);
  }
  if (_progressKey.firstMatch(key) case final m?) {
    if (value is! int) return false;
    return m[2] == 'last_read_at' || _isPage(value);
  }
  if (_entryKey.firstMatch(key) case final m?) {
    if (value is! String) return false;
    return m[1] == 'word_marks' || _isPage(int.tryParse(m[2]!));
  }
  return false;
}

bool _known(String key) =>
    _boolKeys.contains(key) ||
    const {'theme_mode', 'riwaya', 'chosen_riwayat'}.contains(key) ||
    _progressKey.hasMatch(key) ||
    _entryKey.hasMatch(key);

bool _isPage(int? page) =>
    page != null && page >= 1 && page <= PageFonts.pageCount;

bool _same(Object? a, Object? b) =>
    a is List && b is List ? listEquals(a, b) : a == b;

/// يقرأ بيانات القارئ من الجهاز.
ReaderData readReaderData(SharedPreferences prefs) {
  final data = <String, Object>{};
  for (final key in prefs.getKeys()) {
    if (_maps.any(key.endsWith)) {
      final saved = jsonDecode(prefs.getString(key)!) as Map<String, dynamic>;
      for (final e in saved.entries) {
        if (_valid('$key|${e.key}', e.value)) {
          data['$key|${e.key}'] = e.value as Object;
        }
      }
    } else {
      final value = prefs.get(key);
      if (_valid(key, value)) data[key] = value!;
    }
  }
  return data;
}

/// يكتب [next] على الجهاز مكان [current]، ولا يمس إلا ما اختلف.
///
/// القيم الجديدة مقروءة من [prefs] فور الاستدعاء، قبل اكتمال الحفظ.
Future<void> writeReaderData(
  SharedPreferences prefs, {
  required ReaderData current,
  required ReaderData next,
}) {
  final saves = <Future<bool>>[];
  final changedMaps = <String>{};
  for (final key in {...current.keys, ...next.keys}) {
    final value = next[key];
    if (_same(current[key], value) || !_known(key)) continue;
    if (_entryKey.firstMatch(key) case final m?) {
      changedMaps.add(m[1]!);
      continue;
    }
    saves.add(switch (value) {
      null => prefs.remove(key),
      final bool v => prefs.setBool(key, v),
      final int v => prefs.setInt(key, v),
      final String v => prefs.setString(key, v),
      final List<Object?> v => prefs.setStringList(key, v.cast<String>()),
      _ => Future.value(false),
    });
  }
  for (final map in changedMaps) {
    saves.add(
      prefs.setString(
        map,
        jsonEncode({
          for (final e in next.entries)
            if (e.key.startsWith('$map|'))
              e.key.substring(map.length + 1): e.value,
        }),
      ),
    );
  }
  return Future.wait(saves);
}

/// يدمج بيانات الجهاز [local] مع بيانات الحساب [remote].
///
/// [base] آخر ما اتفق عليه الجهاز والحساب، وبه يُعرف من غيّر القيمة منهما
/// ومن حذفها. فإن غيّراها معًا قُدّم في مواضع القراءة الأحدث قراءةً، وفي
/// غيرها ما على الجهاز. وإن كان null (أول ربط لهذا الجهاز) جُمعت البيانات
/// وقُدّم الحساب عند الاختلاف: القارئ يدخل ليستعيد بياناته، وقد سجّل الجهاز
/// الجديد صفحته الأولى للتو.
ReaderData mergeReaderData({
  required ReaderData? base,
  required ReaderData local,
  required ReaderData remote,
}) {
  final merged = <String, Object>{};

  bool localIsNewer(String prefix) {
    final key = '${prefix}last_read_at';
    final l = local[key], r = remote[key];
    return (l is int ? l : 0) >= (r is int ? r : 0);
  }

  Object? pick(String key) {
    final l = local[key], r = remote[key];
    // قيمة من نسخة أحدث من التطبيق: تبقى في الحساب كما هي.
    if (!_known(key)) return r;
    if (_same(l, r)) return l;
    if (base == null) return r ?? l;
    final b = base[key];
    if (_same(l, b)) return r;
    if (_same(r, b)) return l;
    // تعارض: التعديل أولى من الحذف.
    if (l == null || r == null) return l ?? r;
    final progress = _progressKey.firstMatch(key);
    return progress == null || localIsNewer(progress[1]!) ? l : r;
  }

  for (final key in {...local.keys, ...remote.keys}) {
    if (key.endsWith('last_read_at')) continue;
    final value = pick(key);
    if (value != null) merged[key] = value;
  }
  // وقت آخر قراءة يتبع الصفحة التي اختيرت.
  for (final prefix in _prefixes) {
    final timeKey = '${prefix}last_read_at';
    final page = merged['${prefix}last_page'];
    if (page == null) continue;
    final times = [
      if (_same(page, local['${prefix}last_page'])) ?local[timeKey],
      if (_same(page, remote['${prefix}last_page'])) ?remote[timeKey],
    ].whereType<int>();
    if (times.isNotEmpty) {
      merged[timeKey] = times.reduce((a, b) => a > b ? a : b);
    }
  }
  return merged;
}

/// البيانات متساوية. وقت القراءة وحده لا يُعد فرقًا، لأنه يتغير كلما فُتح
/// التطبيق على الصفحة نفسها.
bool sameReaderData(ReaderData a, ReaderData b) => {
  ...a.keys,
  ...b.keys,
}.every((k) => k.endsWith('last_read_at') || _same(a[k], b[k]));

/// كالتي قبلها، لكن دون القيم التي لا تعرفها هذه النسخة فلا تُكتب على الجهاز.
bool sameOnDevice(ReaderData a, ReaderData b) => {
  ...a.keys,
  ...b.keys,
}.where(_known).every((k) => k.endsWith('last_read_at') || _same(a[k], b[k]));

const _version = 1;

String encodeReaderData(ReaderData data) =>
    jsonEncode({'version': _version, 'data': data});

/// يرمي [FormatException] إن كان المحتوى تالفًا أو من نسخة لا نفهمها، حتى
/// لا تُكتب فوقه بيانات الجهاز.
ReaderData decodeReaderData(String content) {
  final json = jsonDecode(content);
  if (json case {'version': _version, 'data': final Map<String, dynamic> map}) {
    return {
      for (final e in map.entries)
        if (e.value != null && (!_known(e.key) || _valid(e.key, e.value)))
          e.key: e.value as Object,
    };
  }
  throw const FormatException('بيانات الحساب بصيغة غير معروفة');
}
