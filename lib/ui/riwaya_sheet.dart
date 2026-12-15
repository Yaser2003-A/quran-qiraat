import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class Riwaya {
  const Riwaya(this.name, this.color, {this.available = false});

  final String name;
  final Color color;
  final bool available;
}

/// الروايات الست المدققة من مجمع الملك فهد. حفص متاحة الآن، والبقية قيد التجهيز.
const riwayat = [
  Riwaya('حفص', Color(0xFF0E5E5B), available: true),
  Riwaya('شعبة', Color(0xFF4C6B2F)),
  Riwaya('ورش', Color(0xFF9A4A1C)),
  Riwaya('قالون', Color(0xFF7A3E6B)),
  Riwaya('الدوري', Color(0xFF2B5FA8)),
  Riwaya('السوسي', Color(0xFF6B5A1E)),
];

/// زر صغير في ترويسة الصفحة يعرض الرواية الحالية ويفتح قائمة الروايات.
class RiwayaChip extends StatelessWidget {
  const RiwayaChip({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final current = riwayat.first;
    return Semantics(
      button: true,
      label: 'الرواية: ${current.name}',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => showRiwayaSheet(context),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Dot(current.color),
              const SizedBox(width: 6),
              Text(current.name, style: TextStyle(fontSize: 13, color: c.ink)),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showRiwayaSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final c = Theme.of(context).extension<MushafColors>()!;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'الرواية',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in riwayat)
                    _RiwayaButton(
                      riwaya: r,
                      selected: r.available,
                      onTap: r.available ? () => Navigator.pop(context) : null,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'بقية الروايات قيد التجهيز وستُضاف قريبًا.',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _RiwayaButton extends StatelessWidget {
  const _RiwayaButton({
    required this.riwaya,
    required this.selected,
    this.onTap,
  });

  final Riwaya riwaya;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : c.surface,
            border: Border.all(color: selected ? AppColors.primary : c.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Dot(selected ? Colors.white : riwaya.color),
              const SizedBox(width: 6),
              Text(
                riwaya.name,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected ? Colors.white : c.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
