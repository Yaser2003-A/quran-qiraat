import 'package:material_ui/material_ui.dart';

import '../data/mushaf_book.dart';
import '../data/reading_progress.dart';
import 'mushaf_page_view.dart';
import 'page_renderer.dart';

/// يقلّب صفحات المصحف من اليمين إلى اليسار، ويحفظ موضع القراءة عند كل صفحة.
class MushafScreen extends StatefulWidget {
  const MushafScreen({
    super.key,
    required this.book,
    required this.progress,
    required this.controller,
    this.onTap,
    this.onPageChanged,
  });

  final MushafBook book;
  final ReadingProgress progress;
  final PageController controller;

  /// لمسة على الصفحة: تُظهر الأشرطة أو تخفيها.
  final VoidCallback? onTap;
  final VoidCallback? onPageChanged;

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _onSettled());
  }

  int? _recorded;

  /// كل ما يلي يجري بعد أن يستقر التقليب، لا أثناءه: حفظ الموضع وإخفاء
  /// الأشرطة يعيدان بناء أجزاء من الواجهة، وتحميل خط جديد يعيد قياس كل نص
  /// ظاهر، وأي من ذلك في منتصف الحركة يُسقط إطارات.
  void _onSettled() {
    if (!mounted || !widget.controller.hasClients) return;
    final number = (widget.controller.page ?? 0).round() + 1;
    if (_recorded != null && _recorded != number) {
      widget.onPageChanged?.call();
    }
    if (_recorded != number) {
      _recorded = number;
      widget.progress.recordPage(number, widget.book.surahsOn(number));
    }
    _preload(number);
  }

  /// يحمّل خطوط الصفحات القريبة دفعة واحدة، فتقع إعادة القياس مرة واحدة
  /// والقارئ واقف على صفحته، وتكون الصفحات جاهزة قبل أن يصل إليها.
  /// ثم تُرسم الصفحات الثلاث على كل جانب في أوقات الفراغ، فيكون التقليب
  /// عرضًا لصور جاهزة.
  void _preload(int number) {
    final book = widget.book;
    for (final d in const [4, -4, 5, -5, 6, -6]) {
      final n = number + d;
      if (n >= 1 && n <= book.pageCount) book.fonts.ensureLoaded(n).ignore();
    }
    PageRenderer.prerender(book, [
      for (final d in const [1, -1, 2, -2, 3, -3]) number + d,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    // داخل اتجاه من اليمين لليسار تأتي الصفحة التالية من اليسار كما في المصحف.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: NotificationListener<ScrollEndNotification>(
          onNotification: (_) {
            _onSettled();
            return false;
          },
          child: PageView.builder(
            controller: widget.controller,
            itemCount: widget.book.pageCount,
            // تُبنى الصفحتان المجاورتان مسبقًا فتكون جاهزة عند التقليب.
            allowImplicitScrolling: true,
            itemBuilder: (context, i) => RepaintBoundary(
              child: MushafPageView(
                book: widget.book,
                number: i + 1,
                onTap: widget.onTap,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
