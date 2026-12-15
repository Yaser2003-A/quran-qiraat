import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/page_fonts.dart';
import '../theme.dart';
import 'mushaf_page_view.dart' show arabicDigits;

/// يقرر ما يظهر بعد شاشة البداية: شاشة تنزيل المصحف إن نقصت ملفات، وإلا [home].
///
/// المصحف لا يعمل دون خطوط صفحاته، لذلك لا يدخل المستخدم التطبيق قبل اكتمالها.
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.fonts, required this.home});

  final PageFonts fonts;
  final Widget home;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  List<int>? _missing;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    // مدة قصيرة لعرض شاشة البداية حتى لا تومض.
    final results = await Future.wait([
      widget.fonts.missingPages(),
      Future<void>.delayed(const Duration(milliseconds: 900)),
    ]);
    if (mounted) setState(() => _missing = results[0] as List<int>);
  }

  @override
  Widget build(BuildContext context) {
    final missing = _missing;
    final Widget child;
    if (missing == null) {
      child = const SplashView(key: ValueKey('splash'));
    } else if (missing.isNotEmpty) {
      child = DownloadScreen(
        key: const ValueKey('download'),
        fonts: widget.fonts,
        missing: missing,
        onDone: () => setState(() => _missing = const []),
      );
    } else {
      child = KeyedSubtree(key: const ValueKey('home'), child: widget.home);
    }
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

/// تنزيل خطوط صفحات المصحف كلها مرة واحدة، مع شريط تقدم وإعادة محاولة.
class DownloadScreen extends StatefulWidget {
  const DownloadScreen({
    super.key,
    required this.fonts,
    required this.missing,
    required this.onDone,
  });

  final PageFonts fonts;
  final List<int> missing;
  final VoidCallback onDone;

  /// الحجم الكلي التقريبي لخطوط الصفحات الـ ٦٠٤.
  static const totalMb = 198;

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  late List<int> _pending = widget.missing;
  late final int _alreadyHave = PageFonts.pageCount - widget.missing.length;
  int _done = 0;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _failed = false);
    try {
      await widget.fonts.downloadAll(
        _pending,
        onProgress: (done, _) {
          if (mounted) setState(() => _done = done);
        },
      );
      if (mounted) widget.onDone();
    } catch (_) {
      // ما نُزّل يبقى محفوظًا، فتُستأنف المحاولة التالية من الصفحات الناقصة فقط.
      final stillMissing = await widget.fonts.missingPages();
      if (!mounted) return;
      if (stillMissing.isEmpty) {
        widget.onDone();
        return;
      }
      setState(() {
        _pending = stillMissing;
        _done = 0;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final have = PageFonts.pageCount - _pending.length + _done;
    final fraction = have / PageFonts.pageCount;
    final percent = (fraction * 100).floor();
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/splash/splash.png', width: 132, height: 132),
              const SizedBox(height: 24),
              Text(
                'تجهيز المصحف',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _alreadyHave == 0
                    ? 'ننزّل صفحات المصحف مرة واحدة (قرابة ${arabicDigits(DownloadScreen.totalMb)} م.ب)، '
                          'ثم يعمل التطبيق دون إنترنت. يُفضّل الاتصال بشبكة Wi‑Fi.'
                    : 'نكمل تنزيل الصفحات الناقصة، ثم يعمل التطبيق دون إنترنت.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, height: 1.7, color: c.muted),
              ),
              const SizedBox(height: 32),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 10,
                  color: AppColors.primary,
                  backgroundColor: c.border,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    'الصفحة ${arabicDigits(have)} من ${arabicDigits(PageFonts.pageCount)}',
                    style: TextStyle(fontSize: 13, color: c.muted),
                  ),
                  const Spacer(),
                  Text(
                    '${arabicDigits(percent)}٪',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              if (_failed) ...[
                Text(
                  'انقطع التنزيل. تأكد من اتصالك بالإنترنت ثم أكمل.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: c.ink),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _start,
                    child: const Text(
                      'إكمال التنزيل',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
