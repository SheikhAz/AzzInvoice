// Ported from tokens.css, base.css, app.css and lib/theme.js.
// Colours are the CSS oklch() values converted to sRGB.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// theme.js: 'light' | 'dark' | 'system' (default).
enum ThemePref {
  light,
  dark,
  system;

  static ThemePref parse(String? value) => ThemePref.values.asNameMap()[value] ?? ThemePref.system;

  ThemeMode get themeMode => switch (this) {
    ThemePref.light => ThemeMode.light,
    ThemePref.dark => ThemeMode.dark,
    ThemePref.system => ThemeMode.system,
  };
}

/// --space-*
abstract final class Space {
  static const double x3s = 2, x2s = 4, xs = 8, sm = 12, md = 16, lg = 24, xl = 40, x2l = 64;
}

/// --radius-*
abstract final class Radii {
  static const double card = 8, stock = 8, input = 6, segTrack = 12, modal = 20, pill = 999;
}

/// --text-*
abstract final class FontSizes {
  static const double xs = 12, sm = 14, md = 16, lg = 19.2, xl = 23.04, x2l = 27.648, x3l = 33.184;
}

/// --dur-* and --ease-*
abstract final class Motion {
  static const micro = Duration(milliseconds: 120);
  static const short = Duration(milliseconds: 220);
  static const long = Duration(milliseconds: 420);
  static const Curve easeOut = Cubic(0.16, 1, 0.3, 1);
  static const Curve easeIn = Cubic(0.7, 0, 0.84, 0);
  static const Curve easeInOut = Cubic(0.65, 0, 0.35, 1);
}

/// Media and container query widths used by app.css.
abstract final class Breakpoints {
  static const double phone = 480; // 30rem
  static const double sm = 640; // 40rem
  static const double md = 768; // 48rem
  static const double nav = 960; // 60rem: bottom tabs become top tabs
  static const double wide = 1024; // 64rem: live bill preview
  static const double tableStack = 704; // 44rem, container query
  static const double wrap = 1120;
}

/// `@media (pointer: coarse)`: touch devices get larger targets.
bool get isCoarsePointer => defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

/// Temporary switches for finding lag, for example
/// `flutter run --profile --dart-define=BLUR=false`. All are on by default.
const bool kDiagBlur = bool.fromEnvironment('BLUR', defaultValue: true);
const bool kDiagShadows = bool.fromEnvironment('SHADOWS', defaultValue: true);
const bool kDiagTexture = bool.fromEnvironment('TEXTURE', defaultValue: true);

const String kFontBody = 'GeneralSans';
const String kFontMono = 'GeistMono';

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.paper,
    required this.paper2,
    required this.paper3,
    required this.ink,
    required this.ink2,
    required this.muted,
    required this.rule,
    required this.rule2,
    required this.accent,
    required this.accentInk,
    required this.accent2,
    required this.focus,
    required this.cotton,
    required this.print,
    required this.board,
    required this.boardType,
    required this.paid,
    required this.gain,
    required this.loss,
    required this.wait,
    required this.info,
    required this.error,
    required this.success,
    required this.shade,
    required this.lit,
    required this.deep,
    required this.themeColor,
    required this.textured,
  });

  final Color paper, paper2, paper3, ink, ink2, muted, rule, rule2;
  final Color accent, accentInk, accent2, focus, cotton, print, board, boardType, paid;
  final Color gain, loss, wait, info, error, success;

  /// Base colours of the shadow recipes; alpha is applied where used.
  final Color shade, lit, deep;

  /// meta[name=theme-color] from theme.js.
  final Color themeColor;

  /// --tex-cotton is `none` in dark mode.
  final bool textured;

  bool get isDark => !textured;

  static const light = AppColors(
    paper: Color(0xFFF8F4F1),
    paper2: Color(0xFFF1ECE8),
    paper3: Color(0xFFE8E1DD),
    ink: Color(0xFF1D1614),
    ink2: Color(0xFF312926),
    muted: Color(0xFF615955),
    rule: Color(0xFFD9D3CF),
    rule2: Color(0xFFC7BFBA),
    accent: Color(0xFFEF8B7B),
    accentInk: Color(0xFF1D1614),
    accent2: Color(0xFFBB3D31),
    focus: Color(0xFFBD3A2B),
    cotton: Color(0xFFFDFBF8),
    print: Color(0xFF221B19),
    board: Color(0xFF1F1917),
    boardType: Color(0xFFF6F3EF),
    paid: Color(0xFFBA4A34),
    gain: Color(0xFF00723B),
    loss: Color(0xFFBA2B28),
    wait: Color(0xFF945A00),
    info: Color(0xFF195DAA),
    error: Color(0xFFBE2323),
    success: Color(0xFF21763C),
    shade: Color(0xFF44302A), // 32% 0.03 50
    lit: Color(0xFFFFFDFA), // 100% 0.005 80
    deep: Color(0xFF030000), // 7% 0.01 40
    themeColor: Color(0xFFF6F3F0),
    textured: true,
  );

  static const dark = AppColors(
    paper: Color(0xFF181210),
    paper2: Color(0xFF221B19),
    paper3: Color(0xFF2D2623),
    ink: Color(0xFFF1EEEA),
    ink2: Color(0xFFDBD6D2),
    muted: Color(0xFFAEA6A0),
    rule: Color(0xFF322C29),
    rule2: Color(0xFF4D4642),
    accent: Color(0xFFEF8B7B),
    accentInk: Color(0xFF1D1614),
    accent2: Color(0xFFF68675),
    focus: Color(0xFFFB8371),
    cotton: Color(0xFF251F1C),
    print: Color(0xFFEEEAE7),
    board: Color(0xFFEFEAE5),
    boardType: Color(0xFF1B1412),
    paid: Color(0xFFEF816A),
    gain: Color(0xFF52CD86),
    loss: Color(0xFFFD736D),
    wait: Color(0xFFE9B452),
    info: Color(0xFF73B6FA),
    error: Color(0xFFF66D62),
    success: Color(0xFF69BA7C),
    shade: Color(0xFF010000), // 5% 0.01 40
    lit: Color(0xFF524C48), // 42% 0.01 60
    deep: Color(0xFF030000),
    themeColor: Color(0xFF1D1A18),
    textured: false,
  );

  /// The invoice sheet stays on light paper in dark mode.
  static const sheet = light;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(covariant AppColors? other, double t) => other == null || t < 0.5 ? this : other;
}

/// Type styles. Colours are passed in so the same styles work on paper and on cotton.
abstract final class AppText {
  static TextStyle body(Color color, {double size = FontSizes.md, FontWeight weight = FontWeight.w400, double height = 1.55}) => TextStyle(
    fontFamily: kFontBody,
    fontSize: size,
    fontWeight: weight,
    height: height,
    color: color,
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// `.fig`: Geist Mono with tabular figures.
  static TextStyle mono(Color color, {double size = FontSizes.md, double height = 1.55}) => TextStyle(
    fontFamily: kFontMono,
    fontSize: size,
    fontWeight: FontWeight.w400,
    height: height,
    color: color,
    letterSpacing: 0,
    fontFeatures: const [FontFeature.tabularFigures()],
    leadingDistribution: TextLeadingDistribution.even,
  );

  static TextStyle _heading(Color color, double size, double height) =>
      body(color, size: size, weight: FontWeight.w600, height: height).copyWith(letterSpacing: -0.03 * size);

  static TextStyle h1(Color c, {double size = FontSizes.x2l}) => _heading(c, size, 1.05);
  static TextStyle h2(Color c, {double size = FontSizes.lg}) => _heading(c, size, 1.05);
  static TextStyle h3(Color c, {double size = FontSizes.md}) => _heading(c, size, 1.2);
  static TextStyle wordmark(Color c) => _heading(c, FontSizes.xl, 1);
}

extension AppThemeContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

abstract final class AppTheme {
  static final ThemeData light = _build(AppColors.light, Brightness.light);
  static final ThemeData dark = _build(AppColors.dark, Brightness.dark);

  static SystemUiOverlayStyle overlayStyle(AppColors c) {
    final icons = c.isDark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: c.themeColor,
      statusBarIconBrightness: icons,
      statusBarBrightness: c.isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: c.cotton,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static ThemeData _build(AppColors c, Brightness brightness) {
    final base = AppText.body(c.ink);
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: kFontBody,
      scaffoldBackgroundColor: c.paper,
      canvasColor: c.cotton,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.board,
        onPrimary: c.boardType,
        secondary: c.accent2,
        onSecondary: c.cotton,
        error: c.error,
        onError: c.cotton,
        surface: c.cotton,
        onSurface: c.ink,
        onSurfaceVariant: c.muted,
        outline: c.rule2,
        outlineVariant: c.rule,
      ),
      textTheme: TextTheme(
        bodyLarge: base,
        bodyMedium: base,
        bodySmall: AppText.body(c.muted, size: FontSizes.sm),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: c.accent,
        selectionColor: c.accent.withValues(alpha: 0.22),
        selectionHandleColor: c.accent,
      ),
      extensions: [c],
    );
  }
}
