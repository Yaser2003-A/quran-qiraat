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

/// مخزن لا يلمس الملفات: الروايات المحمّلة محددة مسبقًا.
class _FakeStore extends RiwayaStore {
  _FakeStore(SharedPreferences prefs, MushafRepository repo, this.preinstalled)
    : super(prefs: prefs, hafsRepo: repo, hafsFonts: PageFonts());

  final Set<RiwayaId> preinstalled;
  final Set<RiwayaId> _have = {};

  @override
  Set<RiwayaId> get installed => _have;
  @override
  bool isInstalled(RiwayaId id) => _have.contains(id);

  @override
  Future<void> refresh() async {
    _have.addAll(preinstalled);
    notifyListeners();
  }

  @override
  Future<void> install(RiwayaId id) async {
    _have.add(id);
    notifyListeners();
  }
}

late MushafRepository repo;
late SharedPreferences prefs;

Widget _app(Set<RiwayaId> installed) {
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

  testWidgets('يطلب تحميل رواية واحدة على الأقل قبل القراءة', (tester) async {
    await tester.pumpWidget(_app({}));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('اختر الروايات'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
    expect(find.text('حمّل رواية لتبدأ'), findsOneWidget);

    // تحميل ورش وحدها يكفي، دون حفص.
    await tester.tap(find.text('تحميل').at(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ابدأ القراءة'));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('يدخل مباشرة إن كانت على الجهاز رواية', (tester) async {
    await tester.pumpWidget(_app({RiwayaId.qaloon}));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });
}
