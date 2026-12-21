import 'mushaf_data.dart';
import 'page_fonts.dart';
import 'riwaya.dart';

/// قراءة رواية في موضع خلاف.
class KhilafReading {
  const KhilafReading(this.text, this.reason, {required this.isFarsh});

  /// الكلمة كما في مصحف الرواية.
  final String text;

  /// وجه الخلاف، مثل «بإدغام الذال في التاء». قد يكون فارغًا.
  final String reason;

  /// فرش (كلمة يتغير لفظها) أو أصول (قاعدة مطّردة كالإمالة والإدغام).
  final bool isFarsh;
}

/// موضع خلاف: الكلمة في حفص، وقراءة كل رواية تخالفها فيه.
class Khilaf {
  const Khilaf(this.hafs, this.readings);
  final String hafs;
  final Map<RiwayaId, KhilafReading> readings;

  bool get hasFarsh => readings.values.any((r) => r.isFarsh);

  static Map<String, Khilaf> fromJson(Map<String, dynamic> json) => {
    for (final e in json.entries)
      e.key: Khilaf(e.value['h'] as String, {
        for (final r in (e.value['v'] as Map<String, dynamic>).entries)
          RiwayaId.values.byName(r.key): KhilafReading(
            (r.value as List)[0] as String,
            (r.value as List)[1] as String,
            isFarsh: (r.value as List)[2] == 'f',
          ),
      }),
  };
}

/// مصحف رواية: صفحات حفص المطابقة للمطبوع بخط مستقل لكل صفحة، مع مواضع
/// الخلاف بين الروايات (المفتاح سورة:آية:كلمة) لتلوين كلمات الرواية [info].
class MushafBook {
  MushafBook(
    this.repo,
    this.fonts, {
    required this.info,
    this.khilaf = const {},
  });

  final MushafRepository repo;
  final PageFonts fonts;
  final RiwayaInfo info;
  final Map<String, Khilaf> khilaf;

  List<Surah> get surahs => repo.surahs;
  int get pageCount => kHafsPageCount;
  Surah surah(int number) => surahs[number - 1];
  int juzOf(int page) => repo.page(page).juz;

  /// السورة المكتوبة في ترويسة الصفحة.
  int headerSurahOf(int page) => repo.page(page).headerSurah;

  /// السور التي تظهر كلماتها في الصفحة.
  Set<int> surahsOn(int page) => repo.page(page).surahs;

  /// قراءة الرواية المعروضة في الموضع إن خالفت حفصًا. في حفص نفسها يُعدّ
  /// الموضع خلافًا إن خالفتها إحدى الروايات المختارة [chosen] (بت لكل رواية).
  KhilafReading? readingAt(String location, int chosen) {
    final k = khilaf[location];
    if (k == null) return null;
    if (info.id != RiwayaId.hafs) return k.readings[info.id];
    final others = [
      for (final e in k.readings.entries)
        if (chosen & (1 << e.key.index) != 0) e.value,
    ];
    if (others.isEmpty) return null;
    final farsh = others.where((r) => r.isFarsh);
    return farsh.isNotEmpty ? farsh.first : others.first;
  }
}
