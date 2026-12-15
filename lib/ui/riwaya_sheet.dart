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

/// قائمة التبديل بين الروايات المحمّلة.
Future<void> showRiwayaSheet(BuildContext context) {
  final store = RiwayaScope.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final c = Theme.of(context).extension<MushafColors>()!;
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
                    for (final r in riwayat)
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
                if (store.installed.length < riwayat.length) ...[
                  const SizedBox(height: 12),
                  Text(
                    'الروايات الباهتة غير محمّلة، ويمكنك تحميلها من الإعدادات.',
                    style: TextStyle(fontSize: 13, color: c.muted),
                  ),
                ],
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
  });

  final RiwayaInfo riwaya;
  final bool selected;
  final VoidCallback? onTap;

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

/// صف رواية في قوائم التحميل: الاسم والحجم، وزر تحميل أو حذف، وشريط تقدم.
class RiwayaDownloadTile extends StatelessWidget {
  const RiwayaDownloadTile({
    super.key,
    required this.riwaya,
    this.allowDelete = true,
  });

  final RiwayaInfo riwaya;
  final bool allowDelete;

  static String formatMb(double mb) {
    if (mb >= 10) return '${arabicDigits(mb.round())} م.ب';
    final tenths = (mb * 10).round();
    return '${arabicDigits(tenths ~/ 10)}٫${arabicDigits(tenths % 10)} م.ب';
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final store = RiwayaScope.of(context);
    final installed = store.isInstalled(riwaya.id);
    final dl = store.download(riwaya.id);
    final downloading = dl != null && dl.error == null;
    final canDelete = allowDelete && installed && store.installed.length > 1;

    // حفص وشعبة تشتركان في خطوط الصفحات: إن كانت إحداهما محمّلة فالأخرى
    // لا تحتاج تحميلًا.
    final sharesPages =
        riwaya.usesPageFonts &&
        riwayat.any(
          (o) =>
              o.usesPageFonts && o.id != riwaya.id && store.isInstalled(o.id),
        );

    final String status;
    if (downloading) {
      status = 'جارٍ التحميل ${arabicDigits((dl.fraction * 100).floor())}٪';
    } else if (dl?.error != null) {
      status = 'انقطع التحميل، حاول مرة أخرى';
    } else if (installed) {
      status = sharesPages
          ? 'محمّلة · تشترك مع ${_partnerName(riwaya)} في الصفحات'
          : 'محمّلة · ${formatMb(riwaya.approxMb)}';
    } else if (sharesPages) {
      status = 'لا تحتاج تحميلًا، تستخدم صفحات ${_partnerName(riwaya)}';
    } else {
      status = 'حجم التحميل ${formatMb(riwaya.approxMb)}';
    }

    Widget action;
    if (downloading) {
      action = SizedBox(
        width: 28,
        height: 28,
        child: CircularProgressIndicator(
          value: dl.fraction == 0 ? null : dl.fraction,
          strokeWidth: 3,
          color: AppColors.primary,
          backgroundColor: c.border,
        ),
      );
    } else if (!installed) {
      action = _SmallButton(
        label: dl?.error != null ? 'إعادة' : 'تحميل',
        filled: true,
        onTap: () => store.install(riwaya.id),
      );
    } else if (canDelete) {
      action = _SmallButton(
        label: 'حذف',
        filled: false,
        onTap: () => _confirmDelete(context, store),
      );
    } else {
      action = Icon(Icons.check_circle, color: AppColors.primary, size: 26);
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _Dot(riwaya.color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      riwaya.fullName,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      status,
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                  ],
                ),
              ),
              action,
            ],
          ),
          if (downloading) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: dl.fraction,
                minHeight: 6,
                color: AppColors.primary,
                backgroundColor: c.border,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _partnerName(RiwayaInfo r) =>
      r.id == RiwayaId.hafs ? 'شعبة' : 'حفص';

  Future<void> _confirmDelete(BuildContext context, RiwayaStore store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('حذف رواية ${riwaya.name}؟'),
        content: Text(
          'ستُحذف ملفاتها من جهازك (${formatMb(riwaya.approxMb)}) '
          'ويمكنك تحميلها مرة أخرى متى شئت.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true) await store.remove(riwaya.id);
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({
    required this.label,
    required this.filled,
    required this.onTap,
  });

  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return Material(
      color: filled ? AppColors.primary : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: filled ? AppColors.primary : c.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: filled ? Colors.white : c.ink,
            ),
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
