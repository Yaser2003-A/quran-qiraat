import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// يحفظ موضع القراءة برقم الصفحة: آخر صفحة عامة، وآخر صفحة في كل سورة.
class ReadingProgress extends ChangeNotifier {
  ReadingProgress(this._prefs, {this.prefix = ''});

  /// يميّز مواضع كل رواية عن غيرها.
  final String prefix;

  String get _lastPageKey => '${prefix}last_page';
  String get _lastReadAtKey => '${prefix}last_read_at';
  String _surahKey(int surah) => '${prefix}surah_page_$surah';

  final SharedPreferences _prefs;

  static Future<ReadingProgress> load() async =>
      ReadingProgress(await SharedPreferences.getInstance());

  int? get lastPage => _prefs.getInt(_lastPageKey);

  DateTime? get lastReadAt {
    final ms = _prefs.getInt(_lastReadAtKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// آخر صفحة وصل إليها القارئ في هذه السورة، أو null إن لم يبدأها.
  int? lastPageInSurah(int surah) => _prefs.getInt(_surahKey(surah));

  /// يُبلّغ الشاشات بعد استعادة المواضع من حساب القارئ.
  void reload() => notifyListeners();

  /// يُستدعى عند ظهور صفحة: يحدّث الموضع العام وموضع كل سورة في الصفحة.
  Future<void> recordPage(int page, Iterable<int> surahsOnPage) async {
    await _prefs.setInt(_lastPageKey, page);
    await _prefs.setInt(_lastReadAtKey, DateTime.now().millisecondsSinceEpoch);
    for (final s in surahsOnPage) {
      await _prefs.setInt(_surahKey(s), page);
    }
    notifyListeners();
  }
}
