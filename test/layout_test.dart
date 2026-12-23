import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_qiraat/data/mushaf_book.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/page_fonts.dart';
import 'package:quran_qiraat/data/riwaya.dart';
import 'package:quran_qiraat/data/riwaya_store.dart';
import 'package:quran_qiraat/data/settings.dart';
import 'package:quran_qiraat/main.dart';
import 'package:quran_qiraat/theme.dart';
import 'package:quran_qiraat/ui/mushaf_page_view.dart';
import 'package:quran_qiraat/ui/riwaya_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// خطوط لا تُحمَّل: يكفي هيكل الصفحة لقياس أبعادها.
class _NoFonts extends PageFonts {
  @override
  Future<void> ensureLoaded(int page) async => throw StateError('no fonts');
}

class _Store extends RiwayaStore {
  _Store(SharedPreferences prefs, MushafRepository repo)
    : super(prefs: prefs, hafsRepo: repo, hafsFonts: _NoFonts());

  late final _book = Future.value(
    MushafBook(hafsRepo, hafsFonts, info: riwayaInfo(RiwayaId.hafs)),
  );

  @override
  Future<MushafBook> book(RiwayaId id) => _book;
}

const _statusBar = 30.0, _cutout = 24.0, _gestureBar = 16.0;

void main() {
  late MushafRepository repo;
  late SharedPreferences prefs;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = await MushafRepository.load();
    // خط الواجهة الحقيقي: خط الاختبارات أعرض منه فيفيض عن الشريط.
    await (FontLoader('Almarai')
          ..addFont(rootBundle.load('assets/fonts/Almarai-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Almarai-Bold.ttf')))
        .load();
  });

  /// يحاكي أندرويد: الهوامش تتغير بعد تبديل وضع الأشرطة بإطارات، لا معه.
  Future<void> pumpApp(WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(400, 860);
    addTearDown(tester.view.reset);
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('qiraat/screen');
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'stableInsets') return null;
      return <int>[
        0, _cutout.toInt(), 0, 0, //
        0, _statusBar.toInt(), 0, _gestureBar.toInt(),
      ];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final store = _Store(prefs, repo);
    final settings = AppSettings(prefs);
    await tester.pumpWidget(
      RiwayaScope(
        store: store,
        child: SettingsScope(
          settings: settings,
          child: MaterialApp(
            theme: buildTheme(Brightness.light),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: HomeShell(store: store, settings: settings),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void systemBars(WidgetTester tester, {required bool visible}) {
    final p = visible
        ? const FakeViewPadding(top: _statusBar, bottom: _gestureBar)
        : const FakeViewPadding(top: _cutout);
    tester.view
      ..padding = p
      ..viewPadding = p;
  }

  /// أبعاد الصفحة وموضع محتواها، ولو كانت خلف شاشة أخرى.
  (Rect, Rect) page(WidgetTester tester) {
    final view = find.byType(MushafPageView, skipOffstage: false).first;
    final body = find
        .descendant(
          of: view,
          matching: find.byType(Expanded, skipOffstage: false),
          skipOffstage: false,
        )
        .evaluate()
        .map((e) => e.renderObject! as RenderBox)
        .reduce((a, b) => a.size.height > b.size.height ? a : b);
    return (tester.getRect(view), body.localToGlobal(Offset.zero) & body.size);
  }

  Rect bar(WidgetTester tester) =>
      tester.getRect(find.widgetWithText(InkWell, 'الإعدادات'));

  Future<void> goTo(WidgetTester tester, String tab) async {
    await tester.tap(find.widgetWithText(InkWell, tab));
    await tester.pump();
  }

  testWidgets('صفحة المصحف لا تتغير أبعادها عند الدخول من شاشة أخرى', (
    tester,
  ) async {
    await pumpApp(tester);
    systemBars(tester, visible: false);
    await tester.pumpAndSettle();
    final fixed = page(tester);
    expect(fixed.$1.size, const Size(400, 860));

    await tester.tapAt(const Offset(200, 840));
    await tester.pumpAndSettle();
    await goTo(tester, 'الإعدادات');
    expect(page(tester), fixed);
    systemBars(tester, visible: true);
    await tester.pumpAndSettle();
    expect(page(tester), fixed);

    // أول إطار في المصحف وأشرطة النظام لم تختفِ بعد، ثم بعد اختفائها.
    await goTo(tester, 'المصحف');
    expect(page(tester), fixed);
    systemBars(tester, visible: false);
    await tester.pumpAndSettle();
    expect(page(tester), fixed);
  });

  testWidgets('لوحة المفاتيح في الفهرس لا تغيّر أبعاد صفحة المصحف', (
    tester,
  ) async {
    await pumpApp(tester);
    systemBars(tester, visible: false);
    await tester.pumpAndSettle();
    final fixed = page(tester);
    await tester.tapAt(const Offset(200, 840));
    await tester.pumpAndSettle();
    await goTo(tester, 'الفهرس');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(page(tester), fixed);
    // وقائمة السور تنتهي فوق لوحة المفاتيح.
    expect(tester.getRect(find.byType(CustomScrollView).last).bottom, 560);
  });

  testWidgets('الشريط السفلي في الموضع نفسه في كل الشاشات', (tester) async {
    await pumpApp(tester);
    systemBars(tester, visible: false);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(200, 840));
    await tester.pumpAndSettle();
    final fixed = bar(tester);

    for (final tab in ['الفهرس', 'الإعدادات']) {
      await goTo(tester, tab);
      expect(bar(tester), fixed);
      systemBars(tester, visible: true);
      await tester.pumpAndSettle();
      expect(bar(tester), fixed);
      // فوق شريط الإيماءات، والمحتوى ينتهي فوق الشريط.
      expect(fixed.bottom, lessThan(860 - _gestureBar));
      final list = find.byType(Scrollable).hitTestable().first;
      expect(tester.getRect(list).bottom, lessThanOrEqualTo(fixed.top));
    }
  });
}
