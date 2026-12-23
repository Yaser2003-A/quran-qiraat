import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'mushaf_page_view.dart' show arabicDigits;

/// زر يعيد القارئ إلى الصفحة التي كان فيها قبل فتح نتيجة البحث، ومعه زر
/// لإخفائه إن أراد البقاء.
class ReturnButton extends StatelessWidget {
  const ReturnButton({
    super.key,
    required this.page,
    required this.onReturn,
    required this.onDismiss,
  });

  final int page;
  final VoidCallback onReturn;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return Material(
      color: c.surface,
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.border),
      ),
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onReturn,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
                child: Row(
                  children: [
                    Icon(Icons.arrow_back, size: 18, color: c.ink),
                    const SizedBox(width: 8),
                    Text(
                      'العودة إلى ص ${arabicDigits(page)}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Semantics(
              button: true,
              label: 'إخفاء زر العودة',
              child: InkWell(
                onTap: onDismiss,
                child: SizedBox(
                  width: 44,
                  child: Icon(Icons.close, size: 18, color: c.muted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
