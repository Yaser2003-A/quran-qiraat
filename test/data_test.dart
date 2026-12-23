import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_qiraat/data/mushaf_book.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/page_fonts.dart';
import 'package:quran_qiraat/data/reading_progress.dart';
import 'package:quran_qiraat/data/riwaya.dart';
import 'package:quran_qiraat/data/riwaya_store.dart';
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

  test('مواضع الخلاف تشير إلى كلمات موجودة في صفحات حفص', () async {
    final repo = await MushafRepository.load();
    final locations = {
      for (final p in repo.pages)
        for (final l in p.lines)
          for (final w in l.words) w.location,
    };
    final khilaf = Khilaf.fromJson(
      jsonDecode(await rootBundle.loadString(RiwayaStore.khilafAsset))
          as Map<String, dynamic>,
    );
    expect(khilaf.length, greaterThan(10000));
    expect(locations.containsAll(khilaf.keys), isTrue);
    // الروايات الخمس كلها لها مواضع خلاف.
    for (final id in RiwayaId.values.where((r) => r != RiwayaId.hafs)) {
      expect(
        khilaf.values.where((k) => k.readings.containsKey(id)).length,
        greaterThan(500),
        reason: id.name,
      );
    }
    // البقرة ٥١: «ٱتَّخَذتُّمُ» بالإدغام عند شعبة، وهو من الأصول.
    final shouba = khilaf['2:51:7']!.readings[RiwayaId.shouba]!;
    expect(shouba.text.contains('\u0630\u062a'), isTrue);
    expect(shouba.reason, contains('إدغام الذال في التاء'));
    // «ما لي» كلمتان في الصفحة: الخلاف على الياء، وما بعدها على «لا».
    expect(khilaf['27:20:5']!.hafs, startsWith('م'));
    expect(khilaf['27:20:6']!.hafs, startsWith('ل'));
    expect(khilaf['15:7:3']!.hafs, startsWith('ت'));
    expect(khilaf['36:22:3']!.hafs, startsWith('ل'));
    // «وعدنا» فرش عند أبي عمرو (البقرة ٥١، الكلمة ٢).
    final doori = khilaf['2:51:2']!.readings[RiwayaId.doori]!;
    expect(doori.isFarsh, isTrue);
    expect(doori.reason, 'بحذف الألف');
  });

  test(
    'الرواية المعروضة تلوّن مواضعها، وحفص تلوّن ما يخالفها فيه غيرها',
    () async {
      final repo = await MushafRepository.load();
      const k = Khilaf('وَعَدۡنَا', {
        RiwayaId.doori: KhilafReading('وَعَدۡنَا', 'بحذف الألف', isFarsh: true),
      });
      MushafBook book(RiwayaId id) => MushafBook(
        repo,
        PageFonts(),
        info: riwayaInfo(id),
        khilaf: {'2:51:2': k},
      );
      final all = RiwayaStore.maskOf(RiwayaId.values);
      expect(book(RiwayaId.doori).readingAt('2:51:2', all)?.isFarsh, isTrue);
      expect(book(RiwayaId.warsh).readingAt('2:51:2', all), isNull);
      expect(book(RiwayaId.hafs).readingAt('2:51:2', all), isNotNull);
      expect(book(RiwayaId.hafs).readingAt('1:1:1', all), isNull);
      // إن لم يختر المستخدم الدوري لا يُلوَّن خلافه في حفص.
      final noDoori = RiwayaStore.maskOf([RiwayaId.hafs, RiwayaId.warsh]);
      expect(book(RiwayaId.hafs).readingAt('2:51:2', noDoori), isNull);
    },
  );
}
