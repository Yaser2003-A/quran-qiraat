import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/page_fonts.dart';
import 'package:quran_qiraat/data/quran_search.dart';
import 'package:quran_qiraat/data/riwaya.dart';
import 'package:quran_qiraat/data/riwaya_store.dart';
import 'package:quran_qiraat/data/settings.dart';
import 'package:quran_qiraat/data/word_marks.dart';
import 'package:quran_qiraat/main.dart';
import 'package:quran_qiraat/theme.dart';
import 'package:quran_qiraat/ui/mushaf_screen.dart';
import 'package:quran_qiraat/ui/riwaya_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// خطوط الصفحات جاهزة دون تنزيل.
class _ReadyFonts extends PageFonts {
  @override
  bool isLoaded(int page) => true;
  @override
  Future<void> ensureLoaded(int page) async {}
}

class _ReadyStore extends RiwayaStore {
  _ReadyStore({required super.prefs, required super.hafsRepo})
    : super(hafsFonts: _ReadyFonts());

  @override
  bool get ready => true;
  @override
  RiwayaId? get current => RiwayaId.hafs;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MushafRepository repo;
  setUpAll(() async {
    repo = await MushafRepository.load();
    await QuranSearch.load();
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
  }

  /// يفتح المصحف على الصفحة ٢٧.
  Future<void> openShell(WidgetTester tester) async {
    // المهام المؤجلة تدور بلا نهاية في زمن الاختبار إن انتظرت توقف الحركة.
    SchedulerBinding.instance.schedulingStrategy = ({
      required int priority,
      required SchedulerBinding scheduler,
    }) => true;
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({'last_page': 27});
    final prefs = await SharedPreferences.getInstance();
    final store = _ReadyStore(prefs: prefs, hafsRepo: repo);
    await tester.runAsync(() => store.book(RiwayaId.hafs));
    final settings = AppSettings(prefs);
    await tester.pumpWidget(
      RiwayaScope(
        store: store,
        child: SettingsScope(
          settings: settings,
          child: WordMarksScope(
            marks: WordMarks(prefs),
            child: MaterialApp(
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: buildTheme(Brightness.light),
              home: HomeShell(store: store, settings: settings),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  int page(WidgetTester tester) =>
      tester
          .widget<MushafScreen>(find.byType(MushafScreen))
          .controller
          .page!
          .round() +
      1;

  Future<void> openResult(
    WidgetTester tester,
    String query,
    String title,
  ) async {
    await tester.tapAt(const Offset(5, 400)); // يُظهر الشريط السفلي
    await settle(tester);
    await tester.tap(find.text('الفهرس').hitTestable());
    await settle(tester);
    await tester.enterText(find.byType(TextField), query);
    await settle(tester);
    await tester.tap(find.text(title));
    await settle(tester);
  }

  final back = find.text('العودة إلى ص ٢٧');

  testWidgets('يعود إلى صفحة القراءة ولو فتح أكثر من نتيجة', (tester) async {
    await openShell(tester);
    expect(back, findsNothing);

    await openResult(tester, 'كرسيه', 'سورة البقرة · الآية ٢٥٥');
    expect(page(tester), 42);
    expect(back, findsOneWidget);

    await openResult(tester, 'الصمد', 'سورة الإخلاص · الآية ٢');
    expect(page(tester), 604);

    await tester.tap(back);
    await settle(tester);
    expect(page(tester), 27);
    expect(back, findsNothing);
  });

  testWidgets('يختفي الزر بطلب القارئ ويبقى في صفحته', (tester) async {
    await openShell(tester);
    await openResult(tester, 'كرسيه', 'سورة البقرة · الآية ٢٥٥');
    await tester.tap(find.bySemanticsLabel('إخفاء زر العودة'));
    await settle(tester);
    expect(back, findsNothing);
    expect(page(tester), 42);
  });
}
