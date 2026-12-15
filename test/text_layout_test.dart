import 'package:flutter_test/flutter_test.dart';
import 'package:quran_qiraat/data/mushaf_data.dart' show LineType;
import 'package:quran_qiraat/data/text_layout.dart';

RiwayaAyah _a(
  int s,
  int a,
  int page,
  int ls,
  int le,
  String text, {
  int? endPage,
}) => RiwayaAyah.fromKfgqpc({
  'sura_no': s,
  'aya_no': a,
  'jozz': 1,
  'page': endPage == null ? page : '$page-$endPage',
  'line_start': ls,
  'line_end': le,
  'aya_text': text,
});

void main() {
  test('يلتزم بسطر بداية الآية ونهايتها ويوازن الأسطر بينهما', () {
    final ayahs = [
      _a(1, 1, 1, 3, 3, 'أ ب ج'),
      _a(1, 2, 1, 4, 5, 'د ه و ز ح ط'),
    ];
    final l = TextLayout.build(
      ayahs,
      measure: (w) => 10,
      spaceWidth: 2,
      pageCount: 1,
    );
    final p = l.page(1);
    expect(p[0].type, LineType.surahHeader);
    expect(p[1].type, LineType.basmala);
    expect(p[2].words, ['أ', 'ب', 'ج']);
    expect(p[3].words, ['د', 'ه', 'و']);
    expect(p[4].words, ['ز', 'ح', 'ط']);
    expect(p[5].type, isNull);
  });

  test('آية تمتد على صفحتين، وسورة التوبة بلا بسملة', () {
    final ayahs = [
      _a(8, 1, 1, 13, 1, 'أ ب ج د ه و', endPage: 2),
      _a(9, 1, 2, 4, 4, 'ز ح'),
    ];
    final l = TextLayout.build(
      ayahs,
      measure: (w) => 10,
      spaceWidth: 2,
      pageCount: 2,
    );
    expect(l.page(1)[12].words, ['أ', 'ب']);
    expect(l.page(1)[14].words, ['ه']);
    expect(l.page(2)[0].words, ['و']);
    expect(l.page(2)[2].type, LineType.surahHeader);
    expect(l.page(2)[2].surah, 9);
    expect(l.page(2)[3].words, ['ز', 'ح']);
  });

  test('رقم الآية يبقى ملتصقًا بآخر كلمة', () {
    final a = _a(1, 1, 1, 3, 3, ' الحمد لله ١');
    expect(a.words, ['الحمد', 'لله ١']);
  });

  test('الترتيب يُحفظ ويُستعاد', () {
    final l = TextLayout.build(
      [_a(1, 1, 1, 3, 3, 'أ ب')],
      measure: (w) => 10,
      spaceWidth: 2,
      pageCount: 1,
    );
    final back = TextLayout.decode(l.encode())!;
    expect(back.page(1)[2].words, ['أ', 'ب']);
    expect(back.page(1)[0].type, LineType.surahHeader);
  });
}
