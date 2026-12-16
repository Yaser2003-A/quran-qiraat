import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/riwaya.dart';
import '../data/riwaya_store.dart';
import '../theme.dart';
import 'riwaya_sheet.dart';

/// يقرر ما يظهر بعد شاشة البداية: اختيار الروايات وتحميلها إن لم تكن على
/// الجهاز رواية، وإلا [home].
///
/// المصحف لا يعمل دون ملفات رواية، لذلك لا يدخل المستخدم واجهة القراءة قبل
/// تحميل رواية واحدة على الأقل. لا يُفرض تحميل حفص.
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.store, required this.home});

  final RiwayaStore store;
  final Widget home;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

enum _Stage { splash, pick, home }

class _StartupGateState extends State<StartupGate> {
  var _stage = _Stage.splash;

  @override
  void initState() {
    super.initState();
    // بعد أول إطار، حتى لا يُبلَّغ عن تغيّر المخزن أثناء البناء.
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    // مدة قصيرة لعرض شاشة البداية حتى لا تومض.
    await Future.wait([
      widget.store.refresh(),
      Future<void>.delayed(const Duration(milliseconds: 900)),
    ]);
    if (!mounted) return;
    setState(() {
      _stage = widget.store.installed.isEmpty ? _Stage.pick : _Stage.home;
    });
  }

  @override
  Widget build(BuildContext context) {
    final child = switch (_stage) {
      _Stage.splash => const SplashView(key: ValueKey('splash')),
      _Stage.pick => RiwayaPickerScreen(
        key: const ValueKey('pick'),
        onContinue: () => setState(() => _stage = _Stage.home),
      ),
      _Stage.home => KeyedSubtree(
        key: const ValueKey('home'),
        child: widget.home,
      ),
    };
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child: child,
    );
  }
}

/// شعار التطبيق واسمه، بنفس شكل شاشة البداية الأصلية في أندرويد وiOS.
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/splash/splash.png', width: 192, height: 192),
            const SizedBox(height: 20),
            Text(
              'القراءات العشر',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).extension<MushafColors>()!.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// أول تشغيل: يختار المستخدم الروايات التي يريدها ويحمّلها.
class RiwayaPickerScreen extends StatelessWidget {
  const RiwayaPickerScreen({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final store = RiwayaScope.of(context);
    final ready = store.installed.isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                children: [
                  Center(
                    child: Image.asset(
                      'assets/splash/splash.png',
                      width: 96,
                      height: 96,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'اختر الروايات',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'حمّل رواية واحدة على الأقل لتبدأ القراءة. بعد التحميل '
                    'يعمل المصحف دون إنترنت، ويمكنك إضافة روايات أو حذفها '
                    'لاحقًا من الإعدادات.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, height: 1.7, color: c.muted),
                  ),
                  const SizedBox(height: 20),
                  for (final r in riwayat) ...[
                    RiwayaDownloadTile(riwaya: r, allowDelete: false),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    'رواية حفص تُعرض بخطوط صفحات المصحف المطبوع، لذلك حجمها أكبر.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: c.border,
                    disabledForegroundColor: c.muted,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: ready ? onContinue : null,
                  child: Text(
                    ready ? 'ابدأ القراءة' : 'حمّل رواية لتبدأ',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
