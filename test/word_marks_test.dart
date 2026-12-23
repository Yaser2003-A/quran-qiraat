import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_qiraat/data/mushaf_book.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/page_fonts.dart';
import 'package:quran_qiraat/data/riwaya.dart';
import 'package:quran_qiraat/data/riwaya_store.dart';
import 'package:quran_qiraat/data/settings.dart';
import 'package:quran_qiraat/data/word_marks.dart';
import 'package:quran_qiraat/theme.dart';
import 'package:quran_qiraat/ui/mushaf_page_view.dart';
import 'package:quran_qiraat/ui/page_renderer.dart';
import 'package:quran_qiraat/ui/riwaya_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// خطوط جاهزة دائمًا، فلا يُنزَّل شيء أثناء الاختبار.
class _ReadyFonts extends PageFonts {
  @override
  bool isLoaded(int page) => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late MushafRepository repo;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = await MushafRepository.load();
  });
  setUp(() => prefs.clear());

  test('التعليم يبقى محفوظًا، ويُزال', () async {
    final marks = WordMarks(prefs);
    await marks.set('2:17:1', MarkColor.green);
    await marks.set('2:17:2', MarkColor.yellow);
    await marks.set('2:17:2', null);
    final reopened = WordMarks(prefs);
    expect(reopened['2:17:1'], MarkColor.green);
    expect(reopened['2:17:2'], isNull);
  });

  testWidgets('الضغط المطوّل يعلّم الكلمة، واللمس يبقى كما كان', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final fonts = _ReadyFonts();
    final marks = WordMarks(prefs);
    final book = MushafBook(
      repo,
      fonts,
      info: riwayaInfo(RiwayaId.shouba),
      khilaf: const {
        '2:17:2': Khilaf('كَمَثَلِ', {
          RiwayaId.shouba: KhilafReading('كَمَثَلِ', 'وجه', isFarsh: true),
        }),
      },
    );
    var taps = 0;
    await tester.pumpWidget(
      RiwayaScope(
        store: RiwayaStore(prefs: prefs, hafsRepo: repo, hafsFonts: fonts),
        child: SettingsScope(
          settings: AppSettings(prefs),
          child: WordMarksScope(
            marks: marks,
            child: MaterialApp(
              theme: buildTheme(Brightness.light),
              builder: (_, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
              home: Scaffold(
                body: MushafPageView(
                  book: book,
                  number: 4,
                  onTap: () => taps++,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final paint = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is RenderedPagePainter,
    );
    RenderedPagePainter painter() =>
        tester.widget<CustomPaint>(paint).painter! as RenderedPagePainter;
    Offset at(String location) =>
        tester.getTopLeft(paint) +
        painter().page.words
            .singleWhere((w) => w.location == location)
            .rect
            .center;

    // كلمة عادية: اللمس للأشرطة، والضغط المطوّل للتعليم.
    await tester.tapAt(at('2:17:1'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    await tester.longPressAt(at('2:17:1'));
    await tester.pumpAndSettle();
    expect(find.text('إزالة التعليم'), findsNothing);
    await tester.tap(find.text('أخضر'));
    await tester.pumpAndSettle();
    expect(marks['2:17:1'], MarkColor.green);
    expect(painter().marks, hasLength(1));
    expect(taps, 1);

    // موضع خلاف: اللمس لبطاقته، والضغط المطوّل للتعليم.
    await tester.longPressAt(at('2:17:2'));
    await tester.pumpAndSettle();
    expect(find.text('تعليم الكلمة'), findsOneWidget);
    await tester.tap(find.text('أصفر'));
    await tester.pumpAndSettle();
    await tester.tapAt(at('2:17:2'));
    await tester.pumpAndSettle();
    expect(find.text('موضع خلاف'), findsOneWidget);
    await tester.tapAt(const Offset(200, 5));
    await tester.pumpAndSettle();

    await tester.longPressAt(at('2:17:1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إزالة التعليم'));
    await tester.pumpAndSettle();
    expect(marks['2:17:1'], isNull);
    expect(painter().marks, hasLength(1));
  });

  test('رقم الآية أول السطر ليس كلمة', () {
    // البقرة ٤٥: آخر كلمة في سطر، ورقم الآية أول السطر التالي (صفحة ٧).
    const c = MushafColors.light;
    final rendered = PageRenderer.render(
      MushafBook(repo, _ReadyFonts(), info: riwayaInfo(RiwayaId.hafs)),
      7,
      PageRenderSpec(
        size: const Size(372, 750),
        ink: c.ink,
        khilaf: c.khilaf,
        usul: c.usul,
        showUsul: true,
        riwayat: 0,
      ),
    );
    expect(rendered.words.where((w) => w.location == '2:45:8'), hasLength(1));
  });
}
