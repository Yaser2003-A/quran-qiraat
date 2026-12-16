import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات التطبيق المحفوظة: المظهر، وتمييز مواضع الأصول.
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs);

  static const _themeKey = 'theme_mode';
  static const _usulKey = 'show_usul';
  final SharedPreferences _prefs;

  static Future<AppSettings> load() async =>
      AppSettings(await SharedPreferences.getInstance());

  ThemeMode get themeMode => ThemeMode.values.firstWhere(
    (m) => m.name == _prefs.getString(_themeKey),
    orElse: () => ThemeMode.system,
  );

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_themeKey, mode.name);
    notifyListeners();
  }

  /// تلوين مواضع الأصول (الإمالة والإدغام والنقل...) مع مواضع الفرش.
  /// مواضع الفرش تُلوَّن دائمًا.
  bool get showUsul => _prefs.getBool(_usulKey) ?? true;

  Future<void> setShowUsul(bool value) async {
    await _prefs.setBool(_usulKey, value);
    notifyListeners();
  }
}

/// يتيح الإعدادات لكل الشاشات، ويعيد بناء ما يعتمد عليها عند تغيّرها.
class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({
    super.key,
    required AppSettings settings,
    required super.child,
  }) : super(notifier: settings);

  static AppSettings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()!.notifier!;
}
