import 'mushaf_data.dart';
import 'page_fonts.dart';
import 'riwaya.dart';
import 'text_layout.dart';

/// مصحف رواية واحدة: صفحاته وسوره، بصرف النظر عن طريقة رسمه.
sealed class MushafBook {
  RiwayaInfo get info;
  List<Surah> get surahs;
  int get pageCount;

  Surah surah(int number) => surahs[number - 1];
  int juzOf(int page);

  /// السورة المكتوبة في ترويسة الصفحة.
  int headerSurahOf(int page);

  /// السور التي تظهر كلماتها في الصفحة.
  Set<int> surahsOn(int page);
}

/// موضع خلاف: الكلمة في حفص، وما يقابلها في الرواية المعروضة.
class Khilaf {
  const Khilaf(this.hafs, this.riwaya, [this.reason = '']);
  final String hafs;
  final String riwaya;

  /// وجه الخلاف، مثل «إدغام الذال في التاء». قد يكون فارغًا.
  final String reason;
}

/// صفحات حفص المطابقة للمطبوع بخط مستقل لكل صفحة. تُعرض عليها أيضًا شعبة،
/// مع [khilaf] لتلوين الكلمات التي تخالف فيها حفصًا (المفتاح سورة:آية:كلمة).
class HafsBook extends MushafBook {
  HafsBook(this.repo, this.fonts, {RiwayaInfo? info, this.khilaf = const {}})
    : info = info ?? riwayaInfo(RiwayaId.hafs);

  final MushafRepository repo;
  final PageFonts fonts;
  final Map<String, Khilaf> khilaf;

  @override
  final RiwayaInfo info;
  @override
  List<Surah> get surahs => repo.surahs;
  @override
  int get pageCount => kHafsPageCount;
  @override
  int juzOf(int page) => repo.page(page).juz;
  @override
  int headerSurahOf(int page) => repo.page(page).headerSurah;
  @override
  Set<int> surahsOn(int page) => repo.page(page).surahs;
}

/// بقية الروايات: نص المجمع بخط الرواية، موزعًا على ١٥ سطرًا في كل صفحة.
class TextRiwayaBook extends MushafBook {
  TextRiwayaBook(this.info, this.layout, this.surahs, this.fontFamily);

  @override
  final RiwayaInfo info;
  final TextLayout layout;
  @override
  final List<Surah> surahs;
  final String fontFamily;

  @override
  int get pageCount => layout.pageCount;
  @override
  int juzOf(int page) => layout.juzOfPage[page - 1];

  @override
  int headerSurahOf(int page) {
    for (final l in layout.page(page)) {
      if (l.type == LineType.text) return l.surah!;
    }
    return 1;
  }

  @override
  Set<int> surahsOn(int page) => {
    for (final l in layout.page(page))
      if (l.words.isNotEmpty) l.surah!,
  };

  /// يبني فهرس السور من الصفحات: اسم السورة ونوعها من بيانات حفص، وعدد
  /// الآيات وصفحة البداية والنهاية من مصحف الرواية نفسها.
  static List<Surah> surahsFrom(List<RiwayaAyah> ayahs, List<Surah> names) {
    final start = <int, int>{};
    final end = <int, int>{};
    final count = <int, int>{};
    for (final a in ayahs) {
      start.putIfAbsent(a.surah, () => a.startLine ~/ linesPerPage + 1);
      end[a.surah] = a.endLine ~/ linesPerPage + 1;
      count[a.surah] = (count[a.surah] ?? 0) + 1;
    }
    return [
      for (final s in names)
        Surah(
          number: s.number,
          name: s.name,
          startPage: start[s.number]!,
          endPage: end[s.number]!,
          ayahCount: count[s.number]!,
          isMadani: s.isMadani,
        ),
    ];
  }
}
