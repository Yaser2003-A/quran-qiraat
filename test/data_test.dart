import 'package:flutter_test/flutter_test.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/reading_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MushafRepository', () {
    late MushafRepository repo;
    setUpAll(() async => repo = await MushafRepository.load());

    test('has 604 pages and 114 surahs', () {
      expect(repo.pages, hasLength(kHafsPageCount));
      expect(repo.surahs, hasLength(114));
      expect(repo.surahs.fold<int>(0, (a, s) => a + s.ayahCount), 6236);
    });

    test('regular pages have 15 lines', () {
      final short = [
        for (final p in repo.pages.skip(2))
          if (p.lines.length != 15) p.number,
      ];
      expect(short, isEmpty);
    });

    test('page 4 is al-Baqarah 17-24 in juz 1', () {
      final p = repo.page(4);
      final words = p.lines.expand((l) => l.words).toList();
      expect(words.first.location, '2:17:1');
      expect(words.last.location, '2:24:13');
      expect(p.headerSurah, 2);
      expect(p.juz, 1);
      // السطر الرابع ينتهي بـ«مِّنَ» والخامس يبدأ بـ«ٱلصَّوَٰعِقِ» كما في مصحف المدينة.
      expect(p.lines[3].words.last.location, '2:19:13');
      expect(p.lines[4].words.first.location, '2:19:14');
    });

    test('glyph codes run without gaps on every page', () {
      for (final p in repo.pages) {
        final codes = [
          for (final w in p.lines.expand((l) => l.words))
            ...w.glyph.replaceAll(' ', '').runes,
        ];
        expect(codes.first, 0xFC41, reason: 'page ${p.number}');
        for (var i = 1; i < codes.length; i++) {
          expect(codes[i], codes[i - 1] + 1, reason: 'page ${p.number}');
        }
      }
    });

    test('juz boundaries', () {
      expect(repo.page(21).juz, 1);
      expect(repo.page(22).juz, 2);
      expect(repo.page(582).juz, 30);
      expect(repo.page(604).juz, 30);
    });

    test('surah start pages', () {
      expect(repo.surah(4).name, 'النساء');
      expect(repo.surah(4).startPage, 77);
      expect(repo.surah(2).endPage, 49);
      expect(repo.surah(114).startPage, 604);
    });
  });

  test('ReadingProgress saves the page per surah', () async {
    SharedPreferences.setMockInitialValues({});
    final progress = await ReadingProgress.load();
    expect(progress.lastPage, isNull);
    await progress.recordPage(49, {2, 3});
    expect(progress.lastPage, 49);
    expect(progress.lastPageInSurah(2), 49);
    expect(progress.lastPageInSurah(3), 49);
    expect(progress.lastPageInSurah(4), isNull);
  });
}
