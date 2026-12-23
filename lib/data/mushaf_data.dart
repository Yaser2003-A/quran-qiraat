import 'dart:convert';

import 'package:flutter/services.dart';

/// عدد صفحات مصحف المدينة (رواية حفص، طبعة ١٤٢١هـ).
const int kHafsPageCount = 604;

enum LineType { surahHeader, basmala, text }

class MushafWord {
  const MushafWord(this.location, this.glyph);

  /// الموضع بصيغة سورة:آية:كلمة.
  final String location;

  /// رمز الكلمة في خط الصفحة (QCF V2). قد يضم رمز رقم الآية بعد مسافة.
  final String glyph;

  int get surah => int.parse(location.split(':')[0]);
}

class MushafLine {
  const MushafLine.header(this.surah)
    : type = LineType.surahHeader,
      words = const [],
      centered = true;
  const MushafLine.basmala()
    : type = LineType.basmala,
      surah = null,
      words = const [],
      centered = true;
  const MushafLine.text(this.words, {this.centered = false})
    : type = LineType.text,
      surah = null;

  final LineType type;
  final int? surah;
  final List<MushafWord> words;

  /// سطر متوسط غير ممتد، كأسطر الفاتحة وأول البقرة وبعض أواخر السور.
  final bool centered;
}

class MushafPage {
  const MushafPage(this.number, this.lines);

  final int number;
  final List<MushafLine> lines;

  /// السور التي تظهر كلماتها في هذه الصفحة.
  Set<int> get surahs => {
    for (final l in lines)
      for (final w in l.words) w.surah,
  };

  /// السورة التي تُكتب في ترويسة الصفحة: أول سورة تبدأ كلماتها في الصفحة.
  int get headerSurah => lines.expand((l) => l.words).map((w) => w.surah).first;

  /// الجزء: يبدأ الجزء الثاني من الصفحة ٢٢، ثم كل عشرين صفحة.
  int get juz => number < 22 ? 1 : ((number - 2) ~/ 20 + 1).clamp(1, 30);
}

class Surah {
  const Surah({
    required this.number,
    required this.name,
    required this.startPage,
    required this.endPage,
    required this.ayahCount,
    required this.isMadani,
  });

  factory Surah.fromJson(Map<String, dynamic> j) => Surah(
    number: j['n'] as int,
    name: j['name'] as String,
    startPage: j['start'] as int,
    endPage: j['end'] as int,
    ayahCount: j['ayahs'] as int,
    isMadani: j['madani'] as bool,
  );

  final int number;
  final String name;
  final int startPage;
  final int endPage;
  final int ayahCount;
  final bool isMadani;

  int get pageCount => endPage - startPage + 1;
}

/// يحمّل بيانات المصحف المضمّنة في التطبيق.
class MushafRepository {
  MushafRepository._(this.pages, this.surahs);

  final List<MushafPage> pages;
  final List<Surah> surahs;

  MushafPage page(int number) => pages[number - 1];
  Surah surah(int number) => surahs[number - 1];

  /// صفحة الكلمة ذات الموضع [location] (سورة:آية:كلمة).
  int pageOf(String location) => _pageOf[location]!;

  late final Map<String, int> _pageOf = {
    for (final p in pages)
      for (final l in p.lines)
        for (final w in l.words) w.location: p.number,
  };

  static Future<MushafRepository> load([AssetBundle? bundle]) async {
    final b = bundle ?? rootBundle;
    final pagesJson =
        jsonDecode(await b.loadString('assets/data/hafs_pages.json')) as List;
    final surahsJson =
        jsonDecode(await b.loadString('assets/data/surahs.json')) as List;
    return MushafRepository._(
      [
        for (var i = 0; i < pagesJson.length; i++)
          MushafPage(i + 1, [
            for (final l in (pagesJson[i] as List).cast<Map<String, dynamic>>())
              _parseLine(l),
          ]),
      ],
      [for (final s in surahsJson) Surah.fromJson(s as Map<String, dynamic>)],
    );
  }

  static MushafLine _parseLine(Map<String, dynamic> l) {
    switch (l['t']) {
      case 'h':
        return MushafLine.header(l['s'] as int);
      case 'b':
        return const MushafLine.basmala();
      default:
        return MushafLine.text([
          for (final w in (l['w'] as List).cast<List>())
            MushafWord(w[0] as String, w[1] as String),
        ], centered: l['c'] == 1);
    }
  }
}
