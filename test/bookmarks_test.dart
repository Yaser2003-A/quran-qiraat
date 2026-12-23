import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_qiraat/data/bookmarks.dart';
import 'package:quran_qiraat/data/mushaf_book.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/page_fonts.dart';
import 'package:quran_qiraat/data/riwaya.dart';
import 'package:quran_qiraat/data/riwaya_store.dart';
import 'package:quran_qiraat/theme.dart';
import 'package:quran_qiraat/ui/bookmark_sheet.dart';
import 'package:quran_qiraat/ui/index_screen.dart';
import 'package:quran_qiraat/ui/riwaya_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MushafRepository repo;
  late SharedPreferences prefs;
  late RiwayaStore store;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = await MushafRepository.load();
  });

  setUp(() async {
    await prefs.clear();
    store = RiwayaStore(prefs: prefs, hafsRepo: repo, hafsFonts: PageFonts());
  });

  test('تُحفظ العلامات باسم أو بلا اسم، وتبقى بعد إعادة الفتح', () async {
    final b = Bookmarks(prefs);
    await b.put(106, '  ورد الصباح ');
    await b.put(4, '');
    await b.put(106, 'مراجعة');
    final again = Bookmarks(prefs);
    expect(
      [for (final m in again.all) (m.page, m.name)],
      [(4, ''), (106, 'مراجعة')],
    );
    await again.remove(4);
    expect(Bookmarks(prefs).on(4), isNull);
    expect(Bookmarks(prefs).count, 1);
  });

  test(
    'العلامات مشتركة بين الروايات، ومنفصلة إن فُعّلت الذاكرة المنفصلة',
    () async {
      await store.bookmarksFor(RiwayaId.warsh).put(50, '');
      expect(store.bookmarksFor(RiwayaId.hafs).on(50), isNotNull);
      await store.setSeparateProgress(true);
      expect(store.bookmarksFor(RiwayaId.warsh).on(50), isNull);
      expect(store.bookmarksFor(RiwayaId.hafs).on(50), isNotNull);
    },
  );

  testWidgets('إضافة علامة من الصفحة ثم فتحها وتعديلها وحذفها من الفهرس', (
    tester,
  ) async {
    int? opened;
    final book = MushafBook(repo, PageFonts(), info: riwayaInfo(RiwayaId.hafs));
    await tester.pumpWidget(
      RiwayaScope(
        store: store,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: IndexScreen(
                      book: book,
                      progress: store.progressFor(RiwayaId.hafs),
                      onOpenPage: (p) => opened = p,
                      onOpenWord: (_, _) {},
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: BookmarkButton(
                      book: book,
                      page: 4,
                      iconPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // حفظ بلا اسم.
    await tester.tap(find.byType(BookmarkButton));
    await tester.pumpAndSettle();
    expect(find.text('حذف العلامة'), findsNothing);
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(store.bookmarksFor(RiwayaId.hafs).on(4)?.name, '');

    await tester.tap(find.text('العلامات (١)'));
    await tester.pumpAndSettle();
    const place = 'سورة البقرة · الجزء ١ · الصفحة ٤';
    await tester.tap(find.text(place));
    expect(opened, 4);

    // تسميتها من القائمة.
    await tester.tap(find.byTooltip('تعديل العلامة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ورد اليوم');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('ورد اليوم'), findsOneWidget);
    expect(find.text(place), findsOneWidget);

    await tester.tap(find.byTooltip('تعديل العلامة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف العلامة'));
    await tester.pumpAndSettle();
    expect(find.text('ورد اليوم'), findsNothing);
    expect(find.textContaining('لا توجد علامات بعد'), findsOneWidget);
  });
}
