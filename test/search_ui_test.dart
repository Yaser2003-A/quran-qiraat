import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_qiraat/data/mushaf_book.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/page_fonts.dart';
import 'package:quran_qiraat/data/quran_search.dart';
import 'package:quran_qiraat/data/reading_progress.dart';
import 'package:quran_qiraat/data/riwaya.dart';
import 'package:quran_qiraat/data/riwaya_store.dart';
import 'package:quran_qiraat/theme.dart';
import 'package:quran_qiraat/ui/index_screen.dart';
import 'package:quran_qiraat/ui/riwaya_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('البحث من الفهرس يعرض الآية مع اسم السورة ويفتح صفحتها', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'last_page': 50});
    final prefs = await SharedPreferences.getInstance();
    final repo = (await tester.runAsync(() async {
      await QuranSearch.load();
      return MushafRepository.load();
    }))!;
    (int, Set<String>)? opened;
    await tester.pumpWidget(
      RiwayaScope(
        store: RiwayaStore(
          prefs: prefs,
          hafsRepo: repo,
          hafsFonts: PageFonts(),
        ),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: IndexScreen(
                book: MushafBook(
                  repo,
                  PageFonts(
                    client: MockClient(
                      (_) async => http.Response('', HttpStatus.notFound),
                    ),
                  ),
                  info: riwayaInfo(RiwayaId.hafs),
                ),
                progress: ReadingProgress(prefs),
                onOpenPage: (_) {},
                onOpenWord: (page, words) => opened = (page, words),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('متابعة القراءة'), findsOneWidget);

    // نص القرآن يُحمَّل خارج الزمن المصطنع للاختبار.
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField), 'كرسيه');
    await settle();
    expect(find.text('متابعة القراءة'), findsNothing);
    expect(find.text('سورة البقرة · الآية ٢٥٥'), findsOneWidget);
    expect(find.text('المواضع: ٢ · الآيات: ٢'), findsOneWidget);

    await tester.tap(find.text('سورة البقرة · الآية ٢٥٥'));
    expect(opened!.$1, 42);
    expect(opened!.$2.single, startsWith('2:255:'));

    // «كرسي» جزء من كلمة، فلا تبقى مع «الكلمة كاملة».
    await tester.enterText(find.byType(TextField), 'رسيه');
    await settle();
    expect(find.text('سورة البقرة · الآية ٢٥٥'), findsOneWidget);
    await tester.tap(find.text('الكلمة كاملة'));
    await settle();
    expect(find.text('لا توجد آية فيها «رسيه»'), findsOneWidget);

    // العلامات والعودة منها لا تمسح ما كُتب في البحث.
    await tester.tap(find.text('العلامات'));
    await settle();
    expect(find.text('متابعة القراءة'), findsOneWidget);
    expect(find.text('لا توجد آية فيها «رسيه»'), findsNothing);
    await tester.tap(find.text('السور').first);
    await settle();
    expect(find.text('لا توجد آية فيها «رسيه»'), findsOneWidget);

    await tester.tap(find.byTooltip('مسح البحث'));
    await settle();
    expect(find.text('متابعة القراءة'), findsOneWidget);
    expect(find.text('الفاتحة'), findsOneWidget);
  });
}
