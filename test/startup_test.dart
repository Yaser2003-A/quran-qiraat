import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_qiraat/data/page_fonts.dart';
import 'package:quran_qiraat/theme.dart';
import 'package:quran_qiraat/ui/startup.dart';

class _FakeFonts extends PageFonts {
  _FakeFonts(this.missing);
  List<int> missing;
  final gate = Completer<void>();

  @override
  Future<List<int>> missingPages() async => missing;

  @override
  Future<void> downloadAll(
    List<int> pages, {
    required void Function(int, int) onProgress,
    int concurrency = 6,
  }) async {
    onProgress(pages.length ~/ 2, 0);
    await gate.future;
    missing = const [];
  }
}

Widget _app(Widget child) => MaterialApp(
  theme: buildTheme(Brightness.light),
  home: Directionality(textDirection: TextDirection.rtl, child: child),
);

void main() {
  testWidgets('يمنع الدخول حتى يكتمل تنزيل الصفحات', (tester) async {
    final fonts = _FakeFonts(List.generate(604, (i) => i + 1));
    await tester.pumpWidget(
      _app(StartupGate(fonts: fonts, home: const Text('HOME'))),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('تجهيز المصحف'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
    expect(find.text('الصفحة ٣٠٢ من ٦٠٤'), findsOneWidget);

    fonts.gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('يدخل مباشرة إن كانت الصفحات محفوظة', (tester) async {
    await tester.pumpWidget(
      _app(StartupGate(fonts: _FakeFonts(const []), home: const Text('HOME'))),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });
}
