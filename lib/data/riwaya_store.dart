import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart'
    show TextPainter, TextSpan, TextStyle, TextDirection;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mushaf_book.dart';
import 'mushaf_data.dart';
import 'page_fonts.dart';
import 'reading_progress.dart';
import 'riwaya.dart';
import 'text_layout.dart';

/// حالة تنزيل رواية جارٍ تنزيلها.
class DownloadState {
  const DownloadState(this.fraction, {this.error});
  final double fraction;
  final Object? error;
}

/// يدير الروايات المحمّلة على الجهاز: التنزيل والحذف والاختيار وفتح المصحف.
///
/// كل رواية مستقلة، ولا يلزم تنزيل حفص. يشترط التطبيق رواية واحدة على الأقل.
class RiwayaStore extends ChangeNotifier {
  RiwayaStore({
    required this.prefs,
    required this.hafsRepo,
    required this.hafsFonts,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final SharedPreferences prefs;
  final MushafRepository hafsRepo;
  final PageFonts hafsFonts;
  final http.Client _client;

  static const _currentKey = 'riwaya';

  final Set<RiwayaId> _installed = {};
  final Map<RiwayaId, DownloadState> _downloads = {};
  final Map<RiwayaId, Future<MushafBook>> _books = {};
  final Map<RiwayaId, ReadingProgress> _progress = {};

  /// على الويب لا يوجد نظام ملفات، فتُحفظ الملفات في الذاكرة (للمعاينة فقط).
  final Map<String, Uint8List> _webFiles = {};

  Set<RiwayaId> get installed => Set.unmodifiable(_installed);
  bool isInstalled(RiwayaId id) => _installed.contains(id);
  DownloadState? download(RiwayaId id) => _downloads[id];

  /// الرواية المعروضة: المختارة إن كانت محمّلة، وإلا أول رواية محمّلة.
  RiwayaId? get current {
    final saved = RiwayaId.values
        .where((r) => r.name == prefs.getString(_currentKey))
        .firstOrNull;
    if (saved != null && isInstalled(saved)) return saved;
    for (final r in riwayat) {
      if (isInstalled(r.id)) return r.id;
    }
    return null;
  }

  Future<void> select(RiwayaId id) async {
    await prefs.setString(_currentKey, id.name);
    notifyListeners();
  }

  /// موضع القراءة لكل رواية على حدة، لأن ترقيم صفحاتها يختلف قليلًا.
  /// حفص تبقى على المفاتيح القديمة حتى لا يضيع موضع من قرأ قبل هذا التحديث.
  ReadingProgress progressFor(RiwayaId id) => _progress.putIfAbsent(
    id,
    () => ReadingProgress(
      prefs,
      prefix: id == RiwayaId.hafs ? '' : '${id.name}_',
    ),
  );

  /// يتحقق من الملفات الموجودة على الجهاز.
  Future<void> refresh() async {
    _installed.clear();
    for (final r in riwayat) {
      if (await _hasFiles(r)) _installed.add(r.id);
    }
    notifyListeners();
  }

  /// حفص وشعبة تشتركان في خطوط الصفحات، فيُحفظ لكل منهما هل اختارها
  /// المستخدم. حفص مختارة افتراضيًا لمن نزّل الخطوط قبل إضافة شعبة.
  String _enabledKey(RiwayaId id) => 'enabled_${id.name}';
  bool _enabled(RiwayaId id) =>
      prefs.getBool(_enabledKey(id)) ?? id == RiwayaId.hafs;

  Future<bool> _hasFiles(RiwayaInfo r) async {
    if (r.usesPageFonts) {
      return _enabled(r.id) && (await hafsFonts.missingPages()).isEmpty;
    }
    return await _exists(r, 'data.json') && await _exists(r, 'font.ttf');
  }

  /// ينزّل الرواية، ويحدّث نسبة التقدم أثناء ذلك.
  Future<void> install(RiwayaId id) async {
    if (_downloads[id] != null && _downloads[id]!.error == null) return;
    final r = riwayaInfo(id);
    _downloads[id] = const DownloadState(0);
    notifyListeners();
    try {
      if (r.usesPageFonts) {
        var missing = await hafsFonts.missingPages();
        final already = PageFonts.pageCount - missing.length;
        await hafsFonts.downloadAll(
          missing,
          onProgress: (done, _) {
            _downloads[id] = DownloadState(
              (already + done) / PageFonts.pageCount,
            );
            notifyListeners();
          },
        );
        missing = await hafsFonts.missingPages();
        if (missing.isNotEmpty) throw StateError('بقيت صفحات ناقصة');
        if (prefs.getBool(_enabledKey(RiwayaId.hafs)) == null) {
          // من يختار شعبة وحدها لا تظهر له حفص محمّلة.
          await prefs.setBool(_enabledKey(RiwayaId.hafs), id == RiwayaId.hafs);
        }
        await prefs.setBool(_enabledKey(id), true);
      } else {
        // الخط صغير، فيُنزَّل أولًا، ثم النص الذي يمثل أغلب الحجم.
        final font = await _get('$kfgqpcDataBaseUrl/${r.fontFile}', (f) {
          _downloads[id] = DownloadState(f * 0.1);
          notifyListeners();
        });
        final data = await _get('$kfgqpcDataBaseUrl/${r.dataFile}', (f) {
          _downloads[id] = DownloadState(0.1 + f * 0.9);
          notifyListeners();
        });
        // يتحقق أن النص سليم قبل حفظه.
        final ayahs = _parse(data);
        if (ayahs.length < 6000) throw const FormatException('ملف ناقص');
        await _write(r, 'font.ttf', font);
        await _write(r, 'data.json', data);
      }
      _downloads.remove(id);
      _installed.add(id);
    } catch (e) {
      _downloads[id] = DownloadState(_downloads[id]?.fraction ?? 0, error: e);
    }
    notifyListeners();
  }

  /// يحذف ملفات الرواية من الجهاز. لا يُسمح بحذف آخر رواية محمّلة.
  Future<void> remove(RiwayaId id) async {
    if (_installed.length <= 1 && isInstalled(id)) {
      throw StateError('يجب إبقاء رواية واحدة على الأقل');
    }
    final r = riwayaInfo(id);
    _installed.remove(id);
    _books.remove(id);
    if (r.usesPageFonts) {
      await prefs.setBool(_enabledKey(id), false);
      // تُحذف الخطوط فقط إن لم تبق رواية أخرى تحتاجها.
      final stillNeeded = riwayat.any(
        (o) => o.usesPageFonts && o.id != id && _installed.contains(o.id),
      );
      if (!stillNeeded) await hafsFonts.deleteAll();
    } else {
      await _deleteDir(r);
    }
    notifyListeners();
  }

  /// حجم ملفات الرواية على الجهاز بالبايت.
  Future<int> sizeOnDisk(RiwayaId id) async {
    final r = riwayaInfo(id);
    if (r.usesPageFonts) return hafsFonts.sizeOnDisk();
    if (kIsWeb) {
      return _webFiles.entries
          .where((e) => e.key.startsWith('${r.id.name}/'))
          .fold<int>(0, (s, e) => s + e.value.length);
    }
    final dir = await _dir(r);
    if (!await dir.exists()) return 0;
    var total = 0;
    await for (final f in dir.list()) {
      if (f is File) total += await f.length();
    }
    return total;
  }

  /// يفتح مصحف الرواية. لغير حفص يُرتَّب النص على الأسطر مرة واحدة ثم يُحفظ.
  Future<MushafBook> book(RiwayaId id) => _books.putIfAbsent(
    id,
    () => _openBook(id).catchError((Object e) {
      _books.remove(id);
      throw e;
    }),
  );

  Future<MushafBook> _openBook(RiwayaId id) async {
    final r = riwayaInfo(id);
    if (r.usesPageFonts) {
      final khilaf = <String, Khilaf>{};
      if (r.khilafAsset != null) {
        final j = jsonDecode(
          await rootBundle.loadString(r.khilafAsset!),
        ) as Map<String, dynamic>;
        j.forEach((loc, v) {
          final m = v as Map<String, dynamic>;
          khilaf[loc] = Khilaf(
            m['h'] as String,
            m['r'] as String,
            (m['w'] as String?) ?? '',
          );
        });
      }
      return HafsBook(hafsRepo, hafsFonts, info: r, khilaf: khilaf);
    }

    final family = 'RW_${id.name}';
    final fontBytes = await _read(r, 'font.ttf');
    await (FontLoader(
      family,
    )..addFont(Future.value(ByteData.sublistView(fontBytes)))).load();

    final ayahs = _parse(await _read(r, 'data.json'));
    TextLayout? layout;
    if (await _exists(r, 'layout.json')) {
      layout = TextLayout.decode(utf8.decode(await _read(r, 'layout.json')));
    }
    if (layout == null) {
      final cache = <String, double>{};
      double measure(String w) => cache.putIfAbsent(w, () {
        final tp = TextPainter(
          text: TextSpan(
            text: w,
            style: TextStyle(fontFamily: family, fontSize: 100),
          ),
          textDirection: TextDirection.rtl,
        )..layout();
        final width = tp.width;
        tp.dispose();
        return width;
      });
      layout = TextLayout.build(
        ayahs,
        measure: measure,
        spaceWidth: measure('ا ا') - 2 * measure('ا'),
      );
      await _write(r, 'layout.json', utf8.encode(layout.encode()));
    }
    return TextRiwayaBook(
      r,
      layout,
      TextRiwayaBook.surahsFrom(ayahs, hafsRepo.surahs),
      family,
    );
  }

  static List<RiwayaAyah> _parse(Uint8List data) => [
    for (final j
        in (jsonDecode(utf8.decode(data)) as List).cast<Map<String, dynamic>>())
      RiwayaAyah.fromKfgqpc(j),
  ];

  Future<Uint8List> _get(String url, void Function(double) onProgress) async {
    final res = await _client.send(http.Request('GET', Uri.parse(url)));
    if (res.statusCode != 200) {
      throw HttpException('تعذّر التنزيل (${res.statusCode})');
    }
    final total = res.contentLength ?? 0;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in res.stream) {
      bytes.add(chunk);
      if (total > 0) onProgress(bytes.length / total);
    }
    return bytes.takeBytes();
  }

  // ---- الملفات ----

  Future<Directory> _dir(RiwayaInfo r) async {
    final root = await getApplicationSupportDirectory();
    return Directory('${root.path}/riwayat/${r.id.name}');
  }

  Future<bool> _exists(RiwayaInfo r, String name) async {
    if (kIsWeb) return _webFiles.containsKey('${r.id.name}/$name');
    return File('${(await _dir(r)).path}/$name').exists();
  }

  Future<Uint8List> _read(RiwayaInfo r, String name) async {
    if (kIsWeb) return _webFiles['${r.id.name}/$name']!;
    return File('${(await _dir(r)).path}/$name').readAsBytes();
  }

  Future<void> _write(RiwayaInfo r, String name, List<int> bytes) async {
    if (kIsWeb) {
      _webFiles['${r.id.name}/$name'] = Uint8List.fromList(bytes);
      return;
    }
    final dir = await _dir(r);
    await dir.create(recursive: true);
    final tmp = File('${dir.path}/$name.part');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename('${dir.path}/$name');
  }

  Future<void> _deleteDir(RiwayaInfo r) async {
    if (kIsWeb) {
      _webFiles.removeWhere((k, _) => k.startsWith('${r.id.name}/'));
      return;
    }
    final dir = await _dir(r);
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
