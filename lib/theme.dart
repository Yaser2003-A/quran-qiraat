import 'package:material_ui/material_ui.dart';

/// ألوان التطبيق كما اعتُمدت في التصميم.
/// القاعدة: الزر المختار بلون التطبيق مع نص أبيض، وغير المختار فاتح بإطار رفيع.
class AppColors {
  static const primary = Color(0xFF0E5E5B);
  static const gold = Color(0xFFA88442);

  // الوضع الفاتح
  static const background = Color(0xFFF6F1E7);
  static const page = Color(0xFFFDF8F0);
  static const surface = Color(0xFFFFFDF8);
  static const border = Color(0xFFD9D1C0);
  static const divider = Color(0xFFE6DECD);
  static const ink = Color(0xFF1E2528);
  static const muted = Color(0xFF5E625F);

  // الوضع الليلي
  static const darkBackground = Color(0xFF14191B);
  static const darkSurface = Color(0xFF1E2528);
  static const darkBorder = Color(0xFF3A4346);
  static const darkInk = Color(0xFFEDE6D6);
  static const darkMuted = Color(0xFFA9AEA9);
  static const darkGold = Color(0xFFC9A866);
}

/// ألوان تتغير بين الوضعين، تُقرأ من الثيم.
class MushafColors extends ThemeExtension<MushafColors> {
  const MushafColors({
    required this.page,
    required this.ink,
    required this.gold,
    required this.frameFill,
    required this.muted,
    required this.border,
    required this.surface,
    required this.khilaf,
    required this.usul,
  });

  final Color page;
  final Color ink;
  final Color gold;
  final Color frameFill;
  final Color muted;
  final Color border;
  final Color surface;

  /// لون الكلمات التي تخالف فيها الرواية حفصًا.
  final Color khilaf;

  /// مواضع الأصول: لون أهدأ من الفرش حتى لا تزدحم الصفحة.
  final Color usul;

  static const light = MushafColors(
    page: AppColors.page,
    ink: Color(0xFF1A1A1A),
    gold: AppColors.gold,
    frameFill: Color(0xFFF4ECDC),
    muted: AppColors.muted,
    border: AppColors.border,
    surface: AppColors.surface,
    khilaf: Color(0xFFB3261E),
    usul: Color(0xFF1F6FA8),
  );

  static const dark = MushafColors(
    page: AppColors.darkBackground,
    ink: AppColors.darkInk,
    gold: AppColors.darkGold,
    frameFill: Color(0xFF22282A),
    muted: AppColors.darkMuted,
    border: AppColors.darkBorder,
    surface: AppColors.darkSurface,
    khilaf: Color(0xFFFF8A80),
    usul: Color(0xFF8CC4F0),
  );

  @override
  MushafColors copyWith() => this;

  @override
  MushafColors lerp(ThemeExtension<MushafColors>? other, double t) =>
      t < 0.5 ? this : (other as MushafColors? ?? this);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: brightness,
    primary: dark ? const Color(0xFF6FC3BC) : AppColors.primary,
    surface: dark ? AppColors.darkSurface : AppColors.surface,
  );
  final ink = dark ? AppColors.darkInk : AppColors.ink;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Almarai',
    scaffoldBackgroundColor: dark
        ? AppColors.darkBackground
        : AppColors.background,
    textTheme: ThemeData(brightness: brightness).textTheme
        .apply(fontFamily: 'Almarai', bodyColor: ink, displayColor: ink),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: ink,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Almarai',
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? AppColors.darkSurface : AppColors.surface,
      indicatorColor: AppColors.primary.withValues(alpha: 0.14),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontFamily: 'Almarai', fontSize: 12),
      ),
    ),
    extensions: [dark ? MushafColors.dark : MushafColors.light],
  );
}
