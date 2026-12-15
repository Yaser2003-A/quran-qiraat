import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mushaf_book.dart';
import 'mushaf_data.dart';
import 'page_fonts.dart';
import 'reading_progress.dart';
import 'riwaya.dart';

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
  });

  final SharedPreferences prefs;
  final MushafRepository hafsRepo;
  final PageFonts hafsFonts;

  static const _currentKey = 'riwaya';

  final Set<RiwayaId> _installed = {};
  final Map<RiwayaId, DownloadState> _downloads = {};
  final Map<RiwayaId, Future<MushafBook>> _books = {};
  final Map<RiwayaId, ReadingProgress> _progress = {};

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

  /// موضع القراءة لكل رواية على حدة. حفص تبقى على المفاتيح القديمة حتى لا
  /// يضيع موضع من قرأ قبل إضافة الروايات.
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

  /// كل الروايات تشترك في خطوط الصفحات، فيُحفظ لكل رواية هل اختارها
  /// المستخدم. حفص مختارة افتراضيًا لمن نزّل الخطوط قبل إضافة الروايات.
  String _enabledKey(RiwayaId id) => 'enabled_${id.name}';
  bool _enabled(RiwayaId id) =>
      prefs.getBool(_enabledKey(id)) ?? id == RiwayaId.hafs;

  Future<bool> _hasFiles(RiwayaInfo r) async =>
      _enabled(r.id) && (await hafsFonts.missingPages()).isEmpty;

  /// ينزّل خطوط الصفحات إن نقصت، ويحدّث نسبة التقدم أثناء ذلك.
  Future<void> install(RiwayaId id) async {
    if (_downloads[id] != null && _downloads[id]!.error == null) return;
    _downloads[id] = const DownloadState(0);
    notifyListeners();
    try {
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
        // من يختار رواية غير حفص لا تظهر له حفص محمّلة.
        await prefs.setBool(_enabledKey(RiwayaId.hafs), id == RiwayaId.hafs);
      }
      await prefs.setBool(_enabledKey(id), true);
      _downloads.remove(id);
      _installed.add(id);
    } catch (e) {
      _downloads[id] = DownloadState(_downloads[id]?.fraction ?? 0, error: e);
    }
    notifyListeners();
  }

  /// يزيل الرواية. لا يُسمح بإزالة آخر رواية محمّلة، وتُحذف خطوط الصفحات
  /// فقط إن لم تبق رواية تحتاجها.
  Future<void> remove(RiwayaId id) async {
    if (_installed.length <= 1 && isInstalled(id)) {
      throw StateError('يجب إبقاء رواية واحدة على الأقل');
    }
    _installed.remove(id);
    _books.remove(id);
    await prefs.setBool(_enabledKey(id), false);
    if (_installed.isEmpty) await hafsFonts.deleteAll();
    notifyListeners();
  }

  /// حجم الملفات على الجهاز بالبايت. الروايات كلها تشترك في خطوط الصفحات.
  Future<int> sizeOnDisk(RiwayaId id) => hafsFonts.sizeOnDisk();

  /// يفتح مصحف الرواية: صفحات حفص مع مواضع الخلاف.
  Future<MushafBook> book(RiwayaId id) => _books.putIfAbsent(
    id,
    () => _openBook(id).catchError((Object e) {
      _books.remove(id);
      throw e;
    }),
  );

  Future<Map<String, Khilaf>>? _khilaf;

  /// مواضع الخلاف بين الروايات، تُقرأ مرة واحدة وتشترك فيها الروايات.
  Future<Map<String, Khilaf>> khilaf() => _khilaf ??= rootBundle
      .loadString(khilafAsset)
      .then((s) => Khilaf.fromJson(jsonDecode(s) as Map<String, dynamic>));

  static const khilafAsset = 'assets/data/khilaf.json';

  Future<MushafBook> _openBook(RiwayaId id) async => MushafBook(
    hafsRepo,
    hafsFonts,
    info: riwayaInfo(id),
    khilaf: await khilaf(),
  );
}
