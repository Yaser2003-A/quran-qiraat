import 'package:material_ui/material_ui.dart';

import '../data/riwaya.dart';
import '../data/settings.dart';
import '../theme.dart';
import 'riwaya_sheet.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return SafeArea(
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'الإعدادات',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),
            Text(
              'المظهر',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (mode, label) in const [
                  (ThemeMode.light, 'فاتح'),
                  (ThemeMode.dark, 'ليلي'),
                  (ThemeMode.system, 'حسب الجهاز'),
                ]) ...[
                  Expanded(
                    child: AppToggleButton(
                      label: label,
                      selected: settings.themeMode == mode,
                      onTap: () => settings.setThemeMode(mode),
                    ),
                  ),
                  if (mode != ThemeMode.system) const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 28),
            Text(
              'مواضع الخلاف',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'الفرش (كلمات يتغير لفظها) يُلوَّن دائمًا بالأحمر. '
              'والأصول (الإمالة والإدغام والنقل والهمز...) تُلوَّن بالأزرق إن شئت.',
              style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (value, label) in const [
                  (true, 'إظهار الأصول'),
                  (false, 'الفرش فقط'),
                ]) ...[
                  Expanded(
                    child: AppToggleButton(
                      label: label,
                      selected: settings.showUsul == value,
                      onTap: () => settings.setShowUsul(value),
                    ),
                  ),
                  if (value) const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 28),
            Text(
              'الشاشة',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'إبقاء الشاشة مضاءة أثناء القراءة دون أن تنطفئ تلقائيًا.',
              style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (value, label) in const [
                  (true, 'مضاءة دائمًا'),
                  (false, 'حسب الجهاز'),
                ]) ...[
                  Expanded(
                    child: AppToggleButton(
                      label: label,
                      selected: settings.keepScreenOn == value,
                      onTap: () => settings.setKeepScreenOn(value),
                    ),
                  ),
                  if (value) const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 28),
            Text(
              'الروايات',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'حمّل ما تريد من الروايات أو احذف ما لا تحتاجه. تبقى رواية واحدة على الأقل.',
              style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
            ),
            const SizedBox(height: 10),
            for (final r in riwayat) ...[
              RiwayaDownloadTile(riwaya: r),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

/// زر بقياسات التطبيق الموحدة: ارتفاع ٤٤، زوايا ١٢، والمختار بلون التطبيق.
class AppToggleButton extends StatelessWidget {
  const AppToggleButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.primary : c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? AppColors.primary : c.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: selected ? Colors.white : c.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
