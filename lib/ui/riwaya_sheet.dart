import 'package:material_ui/material_ui.dart';

import '../data/riwaya.dart';
import '../data/riwaya_store.dart';
import '../theme.dart';
import 'mushaf_page_view.dart' show arabicDigits;

/// يتيح لأي شاشة الوصول إلى مخزن الروايات، ويعيد بناءها عند تغيّره.
class RiwayaScope extends InheritedNotifier<RiwayaStore> {
  const RiwayaScope({
    super.key,
    required RiwayaStore store,
    required super.child,
  }) : super(notifier: store);

  static RiwayaStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RiwayaScope>()!.notifier!;
}

/// زر صغير في ترويسة الصفحة يعرض الرواية الحالية ويفتح قائمة الروايات.
class RiwayaChip extends StatelessWidget {
  const RiwayaChip({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final store = RiwayaScope.of(context);
    final current = riwayaInfo(store.current ?? RiwayaId.hafs);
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

/// قائمة التبديل بين الروايات التي اختارها المستخدم.
Future<void> showRiwayaSheet(BuildContext context) {
  final store = RiwayaScope.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      return ListenableBuilder(
        listenable: store,
        builder: (context, _) => SafeArea(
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
                    for (final r in store.chosenList)
                      _RiwayaButton(
                        riwaya: r,
                        selected: store.current == r.id,
                        onTap: store.isInstalled(r.id)
                            ? () {
                                store.select(r.id);
                                Navigator.pop(context);
                              }
                            : null,
                      ),
                  ],
                ),
              ],
            ),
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
    this.label,
  });

  final RiwayaInfo riwaya;
  final bool selected;
  final VoidCallback? onTap;

  /// النص الظاهر، وإلا الاسم القصير.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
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
                label ?? riwaya.name,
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

/// اختيار عدة روايات: المختارة بلون التطبيق، ولا بد من رواية واحدة على الأقل.
class RiwayatPicker extends StatelessWidget {
  const RiwayatPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final Set<RiwayaId> selected;
  final ValueChanged<Set<RiwayaId>> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final r in riwayat)
          _RiwayaButton(
            riwaya: r,
            selected: selected.contains(r.id),
            label: r.fullName,
            onTap: () {
              final next = {...selected};
              if (!next.remove(r.id)) {
                next.add(r.id);
              } else if (next.isEmpty) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(content: Text('اختر رواية واحدة على الأقل')),
                  );
                return;
              }
              onChanged(next);
            },
          ),
      ],
    );
  }
}

/// بيانات المصحف في الإعدادات: حالتها وحجمها على الجهاز.
class MushafDataTile extends StatelessWidget {
  const MushafDataTile({super.key});

  static String formatMb(double mb) {
    if (mb >= 10) return '${arabicDigits(mb.round())} م.ب';
    final tenths = (mb * 10).round();
    return '${arabicDigits(tenths ~/ 10)}٫${arabicDigits(tenths % 10)} م.ب';
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final store = RiwayaScope.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'بيانات المصحف',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 3),
                FutureBuilder<int>(
                  future: store.sizeOnDisk(),
                  builder: (context, snap) => Text(
                    snap.hasData
                        ? 'محمّلة على جهازك · ${formatMb(snap.data! / 1048576)}'
                        : 'محمّلة على جهازك',
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.check_circle, color: AppColors.primary, size: 26),
        ],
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
