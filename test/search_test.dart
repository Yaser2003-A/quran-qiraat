import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/quran_search.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final search = QuranSearch.parse(File(QuranSearch.asset).readAsStringSync());

  List<String> find(String q, {bool whole = false}) => [
    for (final h in search.search(q, wholeWord: whole))
      '${h.ayah.surah}:${h.ayah.number}',
  ];

  test('يجد الكلمة بالتشكيل وبدونه', () {
    expect(find('الصمد'), ['112:2']);
    expect(find('ٱلصَّمَدُ'), ['112:2']);
  });

  test('يجد الكلمة كيفما كُتبت', () {
    for (final pair in const [
      ('السماوات', 'السموات'),
      ('داوود', 'داود'),
      ('مسؤولا', 'مسئولا'),
      ('رؤوف', 'رءوف'),
      ('إبراهيم', 'ابراهيم'),
      ('الصلاة', 'الصلوة'),
      ('يا أيها', 'ياأيها'),
      ('الرحمن', 'الرحمان'),
    ]) {
      expect(find(pair.$1), isNotEmpty, reason: pair.$1);
      expect(find(pair.$1), find(pair.$2), reason: '$pair');
    }
    expect(find('يؤوده'), contains('2:255'));
  });

  test('الكلمة كاملة لا تطابق ما يحتويها', () {
    expect(find('صمد'), ['112:2']);
    expect(find('صمد', whole: true), isEmpty);
    expect(find('الصمد', whole: true), ['112:2']);
    expect(find('أيها', whole: true), contains('2:21'));
  });

  test('يجد العبارة من أكثر من كلمة', () {
    expect(find('مالك يوم الدين'), ['1:4']);
    expect(find('ملك يوم الدين'), ['1:4']);
    expect(find('يا أيها المدثر'), ['74:1']);
    expect(find('الحي القيو'), ['2:255', '3:2', '20:111']);
    expect(find('الحي القيوم'), ['2:255', '3:2', '20:111']);
    expect(find('الله'), contains('1:2'), reason: 'لله');
    final hit = search.search('قل هو الله أحد').single;
    expect(hit.matched, {0, 1, 2, 3});
  });

  test('عدد مواضع الكلمة في الآية', () {
    final hit = search.search('الناس').firstWhere((h) => h.ayah.surah == 114);
    expect(hit.ayah.number, 1);
    expect(find('الناس').where((a) => a.startsWith('114:')).length, 5);
  });

  test('لا يبحث عن حرف واحد ولا عن غير العربية', () {
    expect(find('ق'), isEmpty);
    expect(find('abc 12'), isEmpty);
    expect(find('زخرفط'), isEmpty);
  });

  test('كل كلمة في البحث لها موضع في صفحات المصحف', () async {
    final repo = await MushafRepository.load();
    final seen = <String>{};
    for (final ayah in search.ayat) {
      for (var i = 0; i < ayah.words.length; i++) {
        for (final loc in ayah.locationsOf(i)) {
          expect(repo.pageOf(loc), greaterThan(0), reason: loc);
          seen.add(loc);
        }
      }
    }
    final onPages = {
      for (final p in repo.pages)
        for (final l in p.lines)
          for (final w in l.words) w.location,
    };
    expect(seen.difference(onPages), isEmpty);
    expect(onPages.difference(seen), isEmpty);
  });

  test('كل آية تنتهي برقمها في صفحات المصحف', () async {
    final repo = await MushafRepository.load();
    final count = <String, int>{};
    for (final p in repo.pages) {
      for (final w in p.lines.expand((l) => l.words)) {
        count[w.location] = (count[w.location] ?? 0) + 1;
      }
    }
    // رقم الآية يشارك آخر كلمة في موضعها، فيتكرر موضع واحد في كل آية.
    expect(count.values.where((n) => n == 2).length, 6236);
    expect(count.values.every((n) => n <= 2), isTrue);
  });
}
