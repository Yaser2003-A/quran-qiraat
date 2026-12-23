import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/page_fonts.dart';
import 'package:quran_qiraat/data/riwaya.dart';
import 'package:quran_qiraat/data/riwaya_store.dart';
import 'package:quran_qiraat/theme.dart';
import 'package:quran_qiraat/ui/riwaya_sheet.dart';
import 'package:quran_qiraat/ui/startup.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مخزن لا يلمس الملفات: حالة البيانات محددة مسبقًا.
class _FakeStore extends RiwayaStore {
  _FakeStore(SharedPreferences prefs, MushafRepository repo, this.preinstalled)
    : super(prefs: prefs, hafsRepo: repo, hafsFonts: PageFonts());

  final bool preinstalled;
  bool _have = false;

  @override
  bool get ready => _have;
  @override
  Set<RiwayaId> get installed =>
      _have ? {for (final r in riwayat) r.id} : const {};

  @override
  Future<void> refresh() async {
    _have = preinstalled;
    notifyListeners();
  }

  @override
  Future<void> installAll() async {
    _have = true;
    notifyListeners();
  }
}

late MushafRepository repo;
late SharedPreferences prefs;

Widget _app(bool installed) {
  final store = _FakeStore(prefs, repo, installed);
  return RiwayaScope(
    store: store,
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: StartupGate(store: store, home: const Text('HOME')),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    repo = await MushafRepository.load();
  });

  setUp(() => prefs.clear());

  testWidgets('يطلب الموافقة على تحميل البيانات كاملة قبل القراءة', (
    tester,
  ) async {
    await tester.pumpWidget(_app(false));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('تحميل بيانات المصحف'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);

    // لا يبدأ التحميل إلا بعد الموافقة، ثم يختار رواياته فيدخل المصحف.
    await tester.tap(find.text('موافق، ابدأ التحميل'));
    await tester.pumpAndSettle();
    expect(find.text('اختر رواياتك'), findsOneWidget);
    await tester.tap(find.text('ورش عن نافع'));
    await tester.pump();
    await tester.tap(find.text('متابعة (٥)'));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(prefs.getStringList('chosen_riwayat'), isNot(contains('warsh')));
  });

  testWidgets('يطلب اختيار الروايات إن لم يخترها من قبل', (tester) async {
    await tester.pumpWidget(_app(true));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('اختر رواياتك'), findsOneWidget);
  });

  testWidgets('يدخل مباشرة إن كانت البيانات على الجهاز', (tester) async {
    await prefs.setStringList('chosen_riwayat', ['hafs', 'shouba']);
    await tester.pumpWidget(_app(true));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  test('الذاكرة مشتركة افتراضيًا، ومنفصلة لكل رواية إن فُعّلت', () async {
    final store = _FakeStore(prefs, repo, true);
    expect(store.separateProgress, isFalse);
    await store.progressFor(RiwayaId.warsh).recordPage(50, const {2});
    expect(store.progressFor(RiwayaId.hafs).lastPage, 50);
    await store.setSeparateProgress(true);
    expect(store.progressFor(RiwayaId.warsh).lastPage, isNull);
    await store.progressFor(RiwayaId.warsh).recordPage(70, const {3});
    expect(store.progressFor(RiwayaId.hafs).lastPage, 50);
    expect(store.progressFor(RiwayaId.warsh).lastPage, 70);
  });

  test('لا يمكن إزالة كل الروايات', () async {
    final store = _FakeStore(prefs, repo, true);
    await store.setChosen({RiwayaId.qaloon});
    await store.setChosen({});
    expect(store.chosen, {RiwayaId.qaloon});
  });
}
