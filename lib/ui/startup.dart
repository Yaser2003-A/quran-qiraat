import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/cloud_sync.dart';
import '../data/riwaya.dart';
import '../data/riwaya_store.dart';
import '../data/screen_awake.dart';
import '../theme.dart';
import 'account_view.dart';
import 'mushaf_page_view.dart' show arabicDigits;
import 'riwaya_sheet.dart';

/// يقرر ما يظهر بعد شاشة البداية: تحميل بيانات المصحف إن لم تكتمل على
/// الجهاز (المصحف لا يعمل دونها)، ثم اختيار الروايات مرة واحدة، ثم [home].
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.store, required this.home});

  final RiwayaStore store;
  final Widget home;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

enum _Stage { splash, download, choose, home }

class _StartupGateState extends State<StartupGate> {
  var _stage = _Stage.splash;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStore);
    // بعد أول إطار، حتى لا يُبلَّغ عن تغيّر المخزن أثناء البناء.
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    super.dispose();
  }

  /// استُعيدت الروايات من حساب القارئ وهو في شاشة اختيارها.
  void _onStore() {
    if (_stage == _Stage.choose && widget.store.hasChosen) {
      setState(() => _stage = _Stage.home);
    }
  }

  Future<void> _check() async {
    // مدة قصيرة لعرض شاشة البداية حتى لا تومض.
    await Future.wait([
      widget.store.refresh(),
      Future<void>.delayed(const Duration(milliseconds: 900)),
    ]);
    if (!mounted) return;
    setState(() {
      _stage = !widget.store.ready ? _Stage.download : _afterDownload;
    });
  }

  _Stage get _afterDownload =>
      widget.store.hasChosen ? _Stage.home : _Stage.choose;

  @override
  Widget build(BuildContext context) {
    final child = switch (_stage) {
      _Stage.splash => const SplashView(key: ValueKey('splash')),
      _Stage.download => DownloadScreen(
        key: const ValueKey('download'),
        onDone: () => setState(() => _stage = _afterDownload),
      ),
      _Stage.choose => ChooseRiwayatScreen(
        key: const ValueKey('choose'),
        onDone: () => setState(() => _stage = _Stage.home),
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
              'مصحف القراءات',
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

/// أول تشغيل: يوافق المستخدم على تحميل بيانات المصحف كاملة، فتتاح الروايات
/// الست كلها. يُكمل التحميل من حيث توقف إن انقطع أو أُغلق التطبيق.
class DownloadScreen extends StatefulWidget {
  const DownloadScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen>
    with WidgetsBindingObserver {
  RiwayaStore? _store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = RiwayaScope.of(context);
    if (_store != store) {
      _store?.removeListener(_onStore);
      _store = store..addListener(_onStore);
    }
  }

  void _onStore() {
    final store = _store!;
    if (store.ready) {
      ScreenAwake.setDownloading(false);
      widget.onDone();
    }
  }

  /// إن انقطع التحميل والتطبيق في الخلفية، يُستأنف عند العودة إليه.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final store = _store;
    if (state == AppLifecycleState.resumed &&
        store != null &&
        store.download?.error != null) {
      _start();
    }
  }

  void _start() {
    ScreenAwake.setDownloading(true);
    _store!.installAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store?.removeListener(_onStore);
    ScreenAwake.setDownloading(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final store = RiwayaScope.of(context);
    final dl = store.download;
    final downloading = dl != null && dl.error == null;
    final failed = dl?.error != null;
    final resumed = store.downloadedFraction > 0;
    final fraction = dl?.fraction ?? store.downloadedFraction;
    final remainingMb = pageFontsApproxMb * (1 - store.downloadedFraction);

    final String label;
    if (downloading) {
      label = 'جارٍ التحميل ${arabicDigits((fraction * 100).floor())}٪';
    } else if (failed) {
      label = 'انقطع التحميل، أعد المحاولة';
    } else if (resumed) {
      label = 'متابعة التحميل';
    } else {
      label = 'موافق، ابدأ التحميل';
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            children: [
              const Spacer(),
              Image.asset('assets/splash/splash.png', width: 112, height: 112),
              const SizedBox(height: 20),
              Text(
                'تحميل بيانات المصحف',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'يحتاج المصحف إلى تحميل صفحاته مرة واحدة '
                '(نحو ${MushafDataTile.formatMb(remainingMb)}). '
                'بعدها تتاح الروايات الست كلها: حفص وشعبة وورش وقالون '
                'والدوري والسوسي، ويعمل التطبيق دون إنترنت.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.8, color: c.muted),
              ),
              const SizedBox(height: 8),
              Text(
                'يُفضَّل الاتصال بشبكة Wi-Fi. تبقى الشاشة مضاءة أثناء التحميل، '
                'وإن انقطع يُكمل من حيث توقف.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.7, color: c.muted),
              ),
              const SizedBox(height: 24),
              if (downloading || resumed || failed)
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 6,
                    color: AppColors.primary,
                    backgroundColor: c.border,
                  ),
                ),
              const Spacer(),
              if (CloudScope.of(context) != null) ...[
                if (CloudScope.of(context)!.account == null) ...[
                  Text(
                    'لك بيانات محفوظة؟ ادخل بحسابك لتستعيد إعداداتك ومواضع '
                    'قراءتك وعلاماتك.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.7,
                      color: c.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const AccountView(canManage: false),
                const SizedBox(height: 12),
              ],
              SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.primary.withValues(
                      alpha: 0.85,
                    ),
                    disabledForegroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: downloading ? null : _start,
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// بعد التحميل: يختار المستخدم الروايات التي يقرأ بها، فلا تظهر في التطبيق
/// إلا هي ولا يُلوَّن إلا خلافها. يمكن تعديلها لاحقًا من الإعدادات.
class ChooseRiwayatScreen extends StatefulWidget {
  const ChooseRiwayatScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<ChooseRiwayatScreen> createState() => _ChooseRiwayatScreenState();
}

class _ChooseRiwayatScreenState extends State<ChooseRiwayatScreen> {
  Set<RiwayaId>? _selected;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final store = RiwayaScope.of(context);
    final selected = _selected ??= store.chosen;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Text(
                'اختر رواياتك',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'اختر الروايات التي تريد القراءة بها. لن تظهر في التطبيق '
                'إلا هي، ولا تُلوَّن إلا الاختلافات بينها. '
                'يمكنك تعديلها في أي وقت من الإعدادات.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.8, color: c.muted),
              ),
              const SizedBox(height: 24),
              Center(
                child: RiwayatPicker(
                  selected: selected,
                  onChanged: (ids) => setState(() => _selected = ids),
                ),
              ),
              const Spacer(),
              SizedBox(
                height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    await store.setChosen(selected);
                    widget.onDone();
                  },
                  child: Text(
                    'متابعة (${arabicDigits(selected.length)})',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
