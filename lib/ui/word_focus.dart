import 'package:material_ui/material_ui.dart';

/// كلمات تُظلَّل في صفحة المصحف ليجدها القارئ بعد فتحها من نتائج البحث.
class WordFocus {
  const WordFocus(this.page, this.locations);

  final int page;

  /// المواضع بصيغة سورة:آية:كلمة.
  final Set<String> locations;
}

class WordFocusScope extends InheritedNotifier<ValueNotifier<WordFocus?>> {
  const WordFocusScope({
    super.key,
    required ValueNotifier<WordFocus?> focus,
    required super.child,
  }) : super(notifier: focus);

  /// الكلمات المظللة في الصفحة [page]، أو مجموعة فارغة.
  static Set<String> of(BuildContext context, int page) {
    final focus = context
        .dependOnInheritedWidgetOfExactType<WordFocusScope>()
        ?.notifier
        ?.value;
    return focus?.page == page ? focus!.locations : const {};
  }
}

/// خلفية ذهبية هادئة خلف الكلمات المظللة، تحت صورة الصفحة.
class WordFocusPainter extends CustomPainter {
  WordFocusPainter(this.rects, this.color);

  final List<Rect> rects;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.32);
    for (final r in rects) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            r.left - 2,
            r.top + r.height * 0.06,
            r.right + 2,
            r.bottom - r.height * 0.06,
          ),
          const Radius.circular(8),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(WordFocusPainter old) =>
      old.rects != rects || old.color != color;
}
