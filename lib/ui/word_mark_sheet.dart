import 'package:material_ui/material_ui.dart';

import '../data/mushaf_book.dart';
import '../data/page_fonts.dart';
import '../data/word_marks.dart';
import '../theme.dart';
import 'mushaf_page_view.dart' show arabicDigits;
import 'page_renderer.dart';

/// لوحة تعليم كلمة: لمسة على لون تعلّم الكلمة به وتغلق اللوحة.
Future<void> showWordMarkSheet(
  BuildContext context, {
  required MushafBook book,
  required int page,
  required WordHit word,
}) {
  final parts = word.location.split(':').map(int.parse).toList();
  final surah = book.surah(parts[0]);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      final c = theme.extension<MushafColors>()!;
      final marks = WordMarksScope.of(context);
      final current = marks[word.location];

      void choose(MarkColor? color) {
        marks.set(word.location, color);
        Navigator.pop(context);
      }

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تعليم الكلمة',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'سورة ${surah.name} · الآية ${arabicDigits(parts[1])}',
                          style: TextStyle(fontSize: 13, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  // الكلمة بخط صفحتها كما تظهر في المصحف.
                  Text(
                    word.glyph,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: PageFonts.familyFor(page),
                      fontSize: 34,
                      color: c.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  for (final color in MarkColor.values) ...[
                    if (color != MarkColor.values.first)
                      const SizedBox(width: 8),
                    Expanded(
                      child: _ColorButton(
                        color: color,
                        selected: color == current,
                        onTap: () => choose(color),
                      ),
                    ),
                  ],
                ],
              ),
              if (current != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    onPressed: () => choose(null),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.ink,
                      backgroundColor: c.surface,
                      side: BorderSide(color: c.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text('إزالة التعليم'),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class _ColorButton extends StatelessWidget {
  const _ColorButton({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final MarkColor color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.extension<MushafColors>()!;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: color.background(theme.brightness),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? theme.colorScheme.primary : c.border,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                color.label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: c.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
