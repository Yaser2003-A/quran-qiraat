import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bookmarks.dart';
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
  static const _chosenKey = 'chosen_riwayat';
  static const _separateKey = 'separate_progress';

  bool _ready = false;
  int _missing = PageFonts.pageCount;
  DownloadState? _download;
  final Map<RiwayaId, Future<MushafBook>> _books = {};
  final Map<String, ReadingProgress> _progress = {};
  final Map<String, Bookmarks> _bookmarks = {};

  /// يُستدعى عند تغيّر موضع القراءة أو العلامات، لحفظها في حساب القارئ.
  VoidCallback? onMemoryChanged;
  void _memoryChanged() => onMemoryChanged?.call();

  final _restored = ValueNotifier(0);

  /// يُبلّغ قبل [notifyListeners] حين تُستعاد بيانات القارئ من حسابه، لينتقل
  /// المصحف إلى موضع القراءة المستعاد.
  Listenable get restored => _restored;

  /// يعيد قراءة الاختيارات والمواضع والعلامات بعد استعادتها من الحساب.
  void reload() {
    _restored.value++;
    for (final p in _progress.values) {
      p.reload();
    }
    for (final b in _bookmarks.values) {
      b.reload();
    }
    notifyListeners();
  }

  /// بيانات المصحف كاملة على الجهاز.
  bool get ready => _ready;

  /// نسبة ما على الجهاز من البيانات، لمتابعة تحميل انقطع.
  double get downloadedFraction => 1 - _missing / PageFonts.pageCount;

  Set<RiwayaId> get installed =>
      _ready ? {for (final r in riwayat) r.id} : const {};
  bool isInstalled(RiwayaId id) => _ready;

  /// التحميل الجاري أو الذي انقطع، وإلا null.
  DownloadState? get download => _download;

  /// الرواية المعروضة: آخر ما اختاره المستخدم من رواياته، وإلا أولها.
  RiwayaId? get current {
    if (!_ready) return null;
    final chosenNow = chosen;
    final saved = RiwayaId.values
        .where((r) => r.name == prefs.getString(_currentKey))
        .firstOrNull;
    if (saved != null && chosenNow.contains(saved)) return saved;
    return chosenList.first.id;
  }

  Future<void> select(RiwayaId id) async {
    await prefs.setString(_currentKey, id.name);
    notifyListeners();
  }

  /// اختار المستخدم رواياته بعد التحميل (أو في الإعدادات).
  bool get hasChosen => prefs.getStringList(_chosenKey) != null;

  /// الروايات التي يقرأ بها المستخدم: تظهر في قائمة التبديل وبطاقة الخلاف،
  /// ولا يُلوَّن في صفحات حفص إلا ما تخالف فيه إحداها. الكل إن لم يختر.
  Set<RiwayaId> get chosen {
    final names = prefs.getStringList(_chosenKey);
    final set = {
      for (final r in RiwayaId.values)
        if (names == null || names.contains(r.name)) r,
    };
    return set.isEmpty ? {for (final r in RiwayaId.values) r} : set;
  }

  /// الروايات المختارة بترتيبها في التطبيق.
  List<RiwayaInfo> get chosenList {
    final set = chosen;
    return [
      for (final r in riwayat)
        if (set.contains(r.id)) r,
    ];
  }

  /// الروايات المختارة في عدد واحد (بت لكل رواية)، لتمييز صور الصفحات.
  int get chosenMask => maskOf(chosen);

  static int maskOf(Iterable<RiwayaId> ids) =>
      ids.fold(0, (m, r) => m | (1 << r.index));

  /// يحفظ اختيار المستخدم، ولا بد من رواية واحدة على الأقل.
  Future<void> setChosen(Set<RiwayaId> ids) async {
    if (ids.isEmpty) return;
    await prefs.setStringList(_chosenKey, [
      for (final r in riwayat)
        if (ids.contains(r.id)) r.id.name,
    ]);
    notifyListeners();
  }

  /// ذاكرة منفصلة لكل رواية. مطفأ افتراضيًا: موضع القراءة واحد تشترك فيه
  /// الروايات كلها، وتغيير الرواية يُبقي القارئ في صفحته.
  bool get separateProgress => prefs.getBool(_separateKey) ?? false;

  Future<void> setSeparateProgress(bool value) async {
    await prefs.setBool(_separateKey, value);
    notifyListeners();
  }

  /// موضع القراءة: مشترك بين الروايات، أو لكل رواية على حدة إن فعّل
  /// المستخدم الذاكرة المنفصلة. الموضع المشترك وموضع حفص على المفاتيح
  /// القديمة حتى لا يضيع موضع من قرأ قبل إضافة الروايات.
  ReadingProgress progressFor(RiwayaId id) {
    final prefix = _memoryPrefix(id);
    return _progress.putIfAbsent(
      prefix,
      () => ReadingProgress(prefs, prefix: prefix)..addListener(_memoryChanged),
    );
  }

  /// العلامات المرجعية: تتبع خيار الذاكرة المنفصلة كموضع القراءة.
  Bookmarks bookmarksFor(RiwayaId id) {
    final prefix = _memoryPrefix(id);
    return _bookmarks.putIfAbsent(
      prefix,
      () => Bookmarks(prefs, prefix: prefix)..addListener(_memoryChanged),
    );
  }

  String _memoryPrefix(RiwayaId id) =>
      separateProgress && id != RiwayaId.hafs ? '${id.name}_' : '';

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
