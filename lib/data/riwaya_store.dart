import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mushaf_book.dart';
import 'mushaf_data.dart';
import 'page_fonts.dart';
import 'reading_progress.dart';
import 'riwaya.dart';

/// حالة تنزيل بيانات المصحف.
class DownloadState {
  const DownloadState(this.fraction, {this.error});
  final double fraction;
  final Object? error;
}

/// يدير بيانات المصحف على الجهاز: تنزيلها، واختيار الرواية، وفتح المصحف.
///
/// الروايات الست كلها تُعرض على صفحات حفص بخطوط الصفحات نفسها، ولا يختلف
/// بينها إلا مواضع الخلاف المضمّنة في التطبيق. لذلك تُنزَّل البيانات مرة واحدة
/// فتصبح الروايات كلها متاحة.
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

  bool _ready = false;
  int _missing = PageFonts.pageCount;
  DownloadState? _download;
  final Map<RiwayaId, Future<MushafBook>> _books = {};
  final Map<RiwayaId, ReadingProgress> _progress = {};

  /// بيانات المصحف كاملة على الجهاز.
  bool get ready => _ready;

  /// نسبة ما على الجهاز من البيانات، لمتابعة تحميل انقطع.
  double get downloadedFraction => 1 - _missing / PageFonts.pageCount;

  Set<RiwayaId> get installed =>
      _ready ? {for (final r in riwayat) r.id} : const {};
  bool isInstalled(RiwayaId id) => _ready;

  /// التحميل الجاري أو الذي انقطع، وإلا null.
  DownloadState? get download => _download;

  /// الرواية المعروضة: المختارة، وإلا حفص.
  RiwayaId? get current {
    if (!_ready) return null;
    return RiwayaId.values
            .where((r) => r.name == prefs.getString(_currentKey))
            .firstOrNull ??
        RiwayaId.hafs;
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
    _missing = (await hafsFonts.missingPages()).length;
    _ready = _missing == 0;
    notifyListeners();
  }

  /// ينزّل ما نقص من بيانات المصحف، ويُكمل من حيث توقف إن انقطع.
  Future<void> installAll() async {
    if (_download != null && _download!.error == null) return;
    _download = DownloadState(downloadedFraction);
    notifyListeners();
    try {
      var missing = await hafsFonts.missingPages();
      final already = PageFonts.pageCount - missing.length;
      await hafsFonts.downloadAll(
        missing,
        onProgress: (done, _) {
          _missing = PageFonts.pageCount - already - done;
          _download = DownloadState(downloadedFraction);
          notifyListeners();
        },
      );
      missing = await hafsFonts.missingPages();
      _missing = missing.length;
      if (missing.isNotEmpty) throw StateError('بقيت صفحات ناقصة');
      _download = null;
      _ready = true;
    } catch (e) {
      _download = DownloadState(downloadedFraction, error: e);
    }
    notifyListeners();
  }

  /// حجم بيانات المصحف على الجهاز بالبايت.
  Future<int> sizeOnDisk() => hafsFonts.sizeOnDisk();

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
