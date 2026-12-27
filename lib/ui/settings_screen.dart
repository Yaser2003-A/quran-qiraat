import 'package:material_ui/material_ui.dart';

import '../data/cloud_sync.dart';
import '../data/settings.dart';
import '../theme.dart';
import 'account_view.dart';
import 'riwaya_sheet.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final store = RiwayaScope.of(context);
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
            if (CloudScope.of(context) != null) ...[
              Text(
                'الحساب',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: c.muted,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'تُحفظ إعداداتك ومواضع قراءتك وعلاماتك في حسابك على غوغل، '
                'فتجدها على أي جهاز تدخل منه. وإن كان في الحساب بيانات سابقة '
                'فهي المقدَّمة عند أول دخول.',
                style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
              ),
              const SizedBox(height: 8),
              const AccountView(),
              const SizedBox(height: 28),
            ],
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
              'تعليم الكلمات',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: c.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'اضغط مطولًا على أي كلمة في الصفحة لتعلّمها بلون أو تزيل '
              'تعليمها.',
              style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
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
              'الروايات التي تقرأ بها: تظهر وحدها في قائمة التبديل وبطاقة '
              'الخلاف، ولا تُلوَّن في رواية حفص إلا الكلمات التي تخالفها فيها. '
              'للتبديل بين الروايات المس اسم الرواية أعلى الصفحة.',
              style: TextStyle(fontSize: 12.5, height: 1.6, color: c.muted),
            ),
            const SizedBox(height: 10),
            RiwayatPicker(selected: store.chosen, onChanged: store.setChosen),
            const SizedBox(height: 12),
            SwitchTile(
              title: 'ذاكرة منفصلة لكل رواية',
              subtitle: store.separateProgress
                  ? 'لكل رواية آخر صفحة قرأتها فيها وتقدّمها في السور '
                        'وعلاماتها المرجعية.'
                  : 'موضع القراءة والعلامات المرجعية مشتركة بين الروايات، '
                        'وتغيير الرواية يُبقيك في صفحتك.',
              value: store.separateProgress,
              onChanged: store.setSeparateProgress,
            ),
            const SizedBox(height: 12),
            const MushafDataTile(),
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

/// خيار يُفعَّل ويُطفأ بمفتاح، في إطار بقياسات التطبيق.
class SwitchTile extends StatelessWidget {
  const SwitchTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: c.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: value,
                onChanged: onChanged,
                activeThumbColor: Colors.white,
                activeTrackColor: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
