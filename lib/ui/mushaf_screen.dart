import 'package:material_ui/material_ui.dart';

import '../data/mushaf_book.dart';
import '../data/reading_progress.dart';
import 'mushaf_page_view.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _preload());
  }

  void _onPageChanged(int index) {
    widget.onPageChanged?.call();
    final number = index + 1;
    widget.progress.recordPage(number, widget.book.surahsOn(number));
  }

  /// يحمّل خطوط الصفحات المجاورة بعد أن يستقر التقليب، لا أثناءه، حتى لا
  /// يزاحم تحميلُ الخط حركةَ الصفحة.
  void _preload() {
    if (!mounted || !widget.controller.hasClients) return;
    final number = (widget.controller.page ?? 0).round() + 1;
    final book = widget.book;
    for (final n in [number + 1, number - 1, number + 2, number - 2]) {
      if (n >= 1 && n <= book.pageCount) book.fonts.ensureLoaded(n).ignore();
    }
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
            _preload();
            return false;
          },
          child: PageView.builder(
            controller: widget.controller,
            itemCount: widget.book.pageCount,
            onPageChanged: _onPageChanged,
            // تُبنى الصفحتان المجاورتان مسبقًا فتكون جاهزة عند التقليب.
            allowImplicitScrolling: true,
            itemBuilder: (context, i) => RepaintBoundary(
              child: MushafPageView(book: widget.book, number: i + 1),
            ),
          ),
        ),
      ),
    );
  }
}
