import 'package:material_ui/material_ui.dart';

import '../data/mushaf_data.dart';
import '../data/page_fonts.dart';
import '../data/reading_progress.dart';
import 'mushaf_page_view.dart';

/// يقلّب صفحات المصحف من اليمين إلى اليسار، ويحفظ موضع القراءة عند كل صفحة.
class MushafScreen extends StatefulWidget {
  const MushafScreen({
    super.key,
    required this.repo,
    required this.fonts,
    required this.progress,
    required this.controller,
    this.onTap,
    this.onPageChanged,
  });

  final MushafRepository repo;
  final PageFonts fonts;
  final ReadingProgress progress;
  final PageController controller;

  /// لمسة على الصفحة: تُظهر الأشرطة أو تخفيها.
  final VoidCallback? onTap;
  final VoidCallback? onPageChanged;

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  void _onPageChanged(int index) {
    widget.onPageChanged?.call();
    final page = widget.repo.page(index + 1);
    widget.progress.recordPage(page.number, page.surahs);
    // تنزيل خط الصفحتين المجاورتين مسبقًا ليكون التقليب سلسًا.
    for (final n in [page.number - 1, page.number + 1]) {
      if (n >= 1 && n <= kHafsPageCount) {
        widget.fonts.ensureLoaded(n).ignore();
      }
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
        child: PageView.builder(
          controller: widget.controller,
          itemCount: kHafsPageCount,
          onPageChanged: _onPageChanged,
          itemBuilder: (context, i) => MushafPageView(
            page: widget.repo.page(i + 1),
            repo: widget.repo,
            fonts: widget.fonts,
          ),
        ),
      ),
    );
  }
}
