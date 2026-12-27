import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_qiraat/data/cloud_sync.dart';
import 'package:quran_qiraat/data/mushaf_book.dart';
import 'package:quran_qiraat/data/mushaf_data.dart';
import 'package:quran_qiraat/data/page_fonts.dart';
import 'package:quran_qiraat/data/riwaya.dart';
import 'package:quran_qiraat/data/riwaya_store.dart';
import 'package:quran_qiraat/data/settings.dart';
import 'package:quran_qiraat/data/word_marks.dart';
import 'package:quran_qiraat/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_fakes.dart';

class _NoFonts extends PageFonts {
  @override
  Future<void> ensureLoaded(int page) async => throw StateError('no fonts');
}

class _Store extends RiwayaStore {
  _Store(SharedPreferences prefs, MushafRepository repo, this._have)
    : super(prefs: prefs, hafsRepo: repo, hafsFonts: _NoFonts());

  bool _have;
  final _open = <RiwayaId, Future<MushafBook>>{};

  @override
  bool get ready => _have;
  @override
  RiwayaId? get current =>
      RiwayaId.values.asNameMap()[prefs.getString('riwaya')] ?? RiwayaId.hafs;
  @override
  Future<void> refresh() async => notifyListeners();
  @override
  Future<void> installAll() async {
    _have = true;
    notifyListeners();
  }

  @override
  Future<int> sizeOnDisk() async => 0;
  @override
  Future<MushafBook> book(RiwayaId id) => _open[id] ??= Future.value(
    MushafBook(hafsRepo, hafsFonts, info: riwayaInfo(id)),
  );
}

void main() {
  late MushafRepository repo;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    repo = await MushafRepository.load();
    await (FontLoader('Almarai')
          ..addFont(rootBundle.load('assets/fonts/Almarai-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Almarai-Bold.ttf')))
        .load();
  });

  Future<(SharedPreferences, CloudSync)> pumpApp(
    WidgetTester tester,
    Map<String, Object> device,
    FakeDrive drive, {
    required bool downloaded,
  }) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 640);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(device);
    final prefs = await SharedPreferences.getInstance();
    final store = _Store(prefs, repo, downloaded);
    final settings = AppSettings(prefs);
    final marks = WordMarks(prefs);
    final cloud = connectCloud(
      store: store,
      settings: settings,
      marks: marks,
      auth: FakeAuth(),
      drive: drive.file,
    );
    addTearDown(cloud.dispose);
    await tester.pumpWidget(
      QiraatApp(store: store, settings: settings, marks: marks, cloud: cloud),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    return (prefs, cloud);
  }

  const saved =
      '{"version":1,"data":{"chosen_riwayat":["hafs","warsh"],'
      '"riwaya":"warsh","last_page":300,"last_read_at":5}}';

  testWidgets('الدخول في شاشة التحميل يستعيد البيانات ويتخطى اختيار الروايات', (
    tester,
  ) async {
    final drive = FakeDrive()..content = saved;
    final (prefs, _) = await pumpApp(tester, {}, drive, downloaded: false);
    await tester.tap(find.text('الدخول بحساب غوغل'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('reader@example.com'), findsOneWidget);
    expect(find.text('بياناتك جاهزة'), findsOneWidget);
    expect(prefs.getInt('last_page'), 300);

    // الدخول لا يبدأ التحميل: يبقى بموافقة القارئ.
    await tester.tap(find.text('موافق، ابدأ التحميل'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('اختر رواياتك'), findsNothing);
    expect(find.byType(HomeShell), findsOneWidget);
    expect(prefs.getInt('last_page'), 300);
    await tester.pump(const Duration(minutes: 1)); // مؤقت الحفظ
  });

  for (final riwaya in ['hafs', 'warsh']) {
    testWidgets('الدخول والمصحف مفتوح ينقله إلى الموضع المستعاد ($riwaya)', (
      tester,
    ) async {
      final drive = FakeDrive()
        ..content = saved.replaceFirst(
          '"riwaya":"warsh"',
          '"riwaya":"$riwaya"',
        );
      final (prefs, cloud) = await pumpApp(
        tester,
        {
          'chosen_riwayat': ['hafs', 'warsh'],
          'riwaya': 'hafs',
          'last_page': 2,
          'last_read_at': 9,
        },
        drive,
        downloaded: true,
      );
      expect(prefs.getInt('last_page'), 2);
      unawaited(cloud.signIn());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(cloud.error, isNull);
      expect(prefs.getInt('last_page'), 300);
      final pages = tester.widget<PageView>(find.byType(PageView));
      expect(pages.controller!.page, 299);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(minutes: 1));
      expect(drive.data['last_page'], 300);
    });
  }
}
