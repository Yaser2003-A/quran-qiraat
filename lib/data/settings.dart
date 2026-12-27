import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screen_awake.dart';

/// إعدادات التطبيق المحفوظة: المظهر، وتمييز مواضع الأصول.
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs);

  static const _themeKey = 'theme_mode';
  static const _usulKey = 'show_usul';
  static const _screenKey = 'keep_screen_on';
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

  /// إبقاء الشاشة مضاءة أثناء استعمال التطبيق. مفعّل افتراضيًا.
  bool get keepScreenOn => _prefs.getBool(_screenKey) ?? true;

  Future<void> setKeepScreenOn(bool value) async {
    await _prefs.setBool(_screenKey, value);
    await applyKeepScreenOn();
    notifyListeners();
  }

  /// يطبّق الإعدادات بعد استعادتها من حساب القارئ.
  void reload() {
    applyKeepScreenOn().ignore();
    notifyListeners();
  }

  /// يطبّق الخيار على الشاشة. يُستدعى عند بدء التطبيق وعند تغييره.
  Future<void> applyKeepScreenOn() => ScreenAwake.setUserChoice(keepScreenOn);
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
