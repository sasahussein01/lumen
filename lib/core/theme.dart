import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'app_settings.dart';
import 'tokens.dart';

export 'kit.dart';
export 'tokens.dart';

const String kFontFamily = 'SFPro';
const List<String> kFontFallback = <String>['Rubik'];
/// The iPhone-like alternative: one grotesque family with a real Arabic face
/// beside it, both SIL Open Font License, and everything shifted heavier.
/// It is a preview switch until he picks between the two.
class LumenType {
  const LumenType._();

  static bool ios = false;

  static String get family => ios ? 'IBMPlexSans' : kFontFamily;
  static List<String> get fallback =>
      ios ? const <String>['IBMPlexSansArabic'] : kFontFallback;
  static String get serifFamily => ios ? 'IBMPlexSans' : kSerifFamily;
  static List<String> get serifFallback =>
      ios ? const <String>['IBMPlexSansArabic'] : kSerifFallback;

  /// Nothing thin or light survives the switch, but the ranks stay apart.
  static FontWeight get weight => ios ? FontWeight.w600 : FontWeight.w400;
  static FontWeight lift(FontWeight w) {
    if (!ios) return w;
    final int v = w.value;
    if (v <= 400) return FontWeight.w600;
    if (v <= 500) return FontWeight.w600;
    if (v <= 600) return FontWeight.w700;
    return FontWeight.w700;
  }
}

const String kSerifFamily = 'Newsreader';
const List<String> kSerifFallback = <String>['Amiri', 'Rubik'];

/// Warm near-black and warm off-white (the design system's palette B). The
/// palette follows the app icon: a monochrome black, white and silver mark.
/// Never pure black, never pure white, and never cool.
class Palette {
  const Palette._();

  static const Color bg = Color(0xFF141413);
  static const Color bgDeep = Color(0xFF0E0E0D);
  static const Color surface = Color(0xFF1C1B1A);
  static const Color surfaceAlt = Color(0xFF262422);
  static const Color surfaceHigh = Color(0xFF33302C);
  static const Color stroke = Color(0x1FFFFFFF);
  static const Color text = Color(0xFFF4F0E8);
  static const Color textDim = Color(0xFFB6B0A6);
  static const Color textFaint = Color(0xFF8D877E);

  // Light mode is the Claude palette he sent: cream page, white cards, warm
  // grey for anything muted. Ink and the mid grey are the two values the
  // palette did not give, so they are set here: #262521 is the warm near-black
  // that keeps body text at full contrast on white, and #6B675C is a blend of
  // that ink and the given grey, used where the grey itself would be too faint
  // to read.
  static const Color bgLight = Color(0xFFF4F3EE);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color surfaceAltLight = Color(0xFFFFFFFF);
  static const Color textLight = Color(0xFF262521);
  static const Color textDimLight = Color(0xFF6B675C);
  static const Color textFaintLight = Color(0xFFB1ADA1);
  static const Color borderLight = Color(0xFFB1ADA1);
}

/// The home screen's own palette, read off the Claude mobile reference he sent
/// (1080x2400 screenshot): a near-white warm page, a white composer card, and
/// a pale pill row inside it. These are the reference's values, used only on
/// that screen, so the rest of the light theme keeps the palette he chose.
@immutable
class HomeColors {
  const HomeColors({
    required this.page,
    required this.card,
    required this.pale,
    required this.ink,
    required this.grey,
    required this.hairline,
    required this.signal,
    required this.burst,
    required this.shadow,
  });

  final Color page, card, pale, ink, grey, hairline, signal, burst, shadow;

  static HomeColors of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  static const HomeColors light = HomeColors(
    page: Color(0xFFF9F9F7),
    card: Color(0xFFFFFFFF),
    pale: Color(0xFFF0EFEB),
    ink: Color(0xFF262521),
    grey: Color(0xFF8A8880),
    hairline: Color(0xFFEFEEE9),
    // Warm clay, not the reference's blue-violet: he does not want blue
    // anywhere in the app. 4.97 on the pale row in light mode.
    signal: Color(0xFFA9492A),
    burst: Color(0xFFD97757),
    shadow: Color(0x1A2B2620),
  );

  static const HomeColors dark = HomeColors(
    page: Palette.bg,
    card: Palette.surface,
    pale: Color(0xFF262422),
    ink: Palette.text,
    grey: Color(0xFF9A948A),
    hairline: Color(0x14FFFFFF),
    signal: Color(0xFFE08A68),
    burst: Color(0xFFE08A68),
    shadow: Color(0x66000000),
  );
}

/// Accent seeds from the design system's A2 table. Frost Gray is the default and
/// the seed the app's own identity is built from; the rest are calmer options.
const Map<AccentChoice, int> kAccentSeeds = <AccentChoice, int>{
  AccentChoice.sand: 0xFF2B2F36, // Frost Gray
  AccentChoice.sage: 0xFF1B6B4A, // Bamboo Green
  AccentChoice.amber: 0xFF8A5A00, // Amber Gold
  AccentChoice.clay: 0xFF8C4B3B, // Terracotta Clay
  AccentChoice.rose: 0xFF86506E, // Smoky Rose
};

/// The seed itself is too dark to sit on a near-black canvas, so dark mode uses
/// its lifted tint (a silver), which is also the icon's own colour. Light mode
/// uses the seed as-is: a dark accent on off-white keeps the CTA at high
/// contrast.
/// The accent is lifted in dark mode so icons and labels read on a black
/// page, which makes it too pale to fill a button under white text. A filled
/// primary uses clay in that case, so the label always has contrast.
Color primaryFill(Color accent) {
  if (accent.computeLuminance() <= 0.42) return accent;
  return const Color(0xFFB5512F);
}

Color accentColorOf(AccentChoice choice, {bool dark = true}) {
  final Color seed = Color(
    dark
        ? (kAccentSeeds[choice] ?? kAccentSeeds[AccentChoice.sand]!)
        : (kAccentSeedsLight[choice] ?? kAccentSeedsLight[AccentChoice.sand]!),
  );
  // Light mode uses the seed as it is: a mid-dark accent on cream keeps every
  // button label readable without lifting it.
  return dark ? _lift(seed, .82) : seed;
}

/// The same accent choices seen in light mode. The identity accent becomes
/// Claude clay here, because that is the accent the light palette is built
/// around; the other choices keep their own colour.
const Map<AccentChoice, int> kAccentSeedsLight = <AccentChoice, int>{
  AccentChoice.sand: 0xFFC15F3C, // Claude clay
  AccentChoice.sage: 0xFF1B6B4A,
  AccentChoice.amber: 0xFF8A5A00,
  AccentChoice.clay: 0xFF8C4B3B,
  AccentChoice.rose: 0xFF86506E,
};

Color _lift(Color c, double amount) => Color.fromARGB(
  255,
  ((c.r + (1 - c.r) * amount) * 255).round(),
  ((c.g + (1 - c.g) * amount) * 255).round(),
  ((c.b + (1 - c.b) * amount) * 255).round(),
);

/// Cheap by design: the app runs the shader-free glass tier.
GlassQuality glassQualityOf(QualityChoice choice) => GlassQuality.minimal;

TextStyle appText({
  double size = 15,
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
  double? letterSpacing,
  TextDecoration? decoration,
}) {
  return TextStyle(
    fontFamily: LumenType.family,
    fontFamilyFallback: LumenType.fallback,
    fontSize: size,
    fontWeight: LumenType.lift(weight),
    color: color,
    height: height,
    letterSpacing: letterSpacing,
    decoration: decoration,
    // The variable-weight axis belongs to the variable family; the
    // iPhone-style variant ships real static faces, so it must not carry it.
    fontVariations: LumenType.ios
        ? null
        : <FontVariation>[
            FontVariation('wght', weight.value.toDouble()),
          ],
  );
}

/// Display serif: Latin Newsreader, Arabic falls back to Amiri. Only for
/// greetings, onboarding titles and the drawer brand.
TextStyle appSerif({
  double size = 32,
  FontWeight weight = FontWeight.w500,
  Color? color,
  double? height,
  double? letterSpacing,
}) {
  return TextStyle(
    fontFamily: LumenType.serifFamily,
    fontFamilyFallback: LumenType.serifFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height ?? 1.25,
    letterSpacing: letterSpacing,
  );
}

ThemeData buildAppTheme(AppSettings settings, Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  final Color accent = accentColorOf(settings.accent, dark: dark);
  final AppColors c = AppColors.make(
    brightness: brightness,
    accent: accent,
    warm: true,
  );

  final ColorScheme scheme =
      ColorScheme.fromSeed(seedColor: accent, brightness: brightness).copyWith(
        primary: c.accent,
        onPrimary: c.onAccent,
        surface: c.surface1,
        onSurface: c.text,
        error: c.danger,
        onError: Colors.white,
        outline: c.border,
      );

  final TextTheme tt = TextTheme(
    displayLarge: appSerif(size: 40, height: 1.15, color: c.text),
    displayMedium: appSerif(size: 32, height: 1.25, color: c.text),
    headlineSmall: appText(
      size: 24,
      weight: FontWeight.w700,
      color: c.text,
      letterSpacing: -0.2,
      height: 1.3,
    ),
    titleLarge: appText(
      size: 20,
      weight: FontWeight.w700,
      color: c.text,
      height: 1.35,
    ),
    titleMedium: appText(
      size: 17,
      weight: FontWeight.w600,
      color: c.text,
      height: 1.4,
    ),
    bodyLarge: appText(size: 17, color: c.text, height: 1.6),
    bodyMedium: appText(size: 15, color: c.textDim, height: 1.55),
    bodySmall: appText(size: 13, color: c.textFaint, height: 1.45),
    labelLarge: appText(size: 16, weight: FontWeight.w600, color: c.text),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    extensions: <ThemeExtension<dynamic>>[c],
    fontFamily: kFontFamily,
    textTheme: tt,
    primaryTextTheme: tt,
    splashFactory: InkSparkle.splashFactory,
    highlightColor: Colors.transparent,
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: c.textDim, size: 24),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: tt.titleLarge,
      iconTheme: IconThemeData(color: c.text),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) =>
            s.contains(WidgetState.selected) ? c.onAccent : c.textDim,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) =>
            s.contains(WidgetState.selected) ? c.accent : c.surface3,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.text,
      contentTextStyle: tt.bodyMedium?.copyWith(color: c.bg),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(R.pill),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface1,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(R.xl)),
      ),
    ),
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: accent,
      barBackgroundColor: Colors.transparent,
      textTheme: CupertinoTextThemeData(textStyle: appText(color: c.text)),
    ),
    // A short fade-through instead of the long platform slide: pages arrive
    // without the whole screen sliding, which is what makes moving around the
    // app feel quick rather than heavy.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: LumenPageTransition(),
        TargetPlatform.iOS: LumenPageTransition(),
        TargetPlatform.macOS: LumenPageTransition(),
        TargetPlatform.windows: LumenPageTransition(),
        TargetPlatform.linux: LumenPageTransition(),
      },
    ),
  );
}

/// Flat wallpaper. No blur layers, no filters: the cheapest backdrop that still
/// reads as depth behind the chrome. A very soft radial wash, as the design
/// system allows.
class AppBackground extends StatelessWidget {
  const AppBackground({
    super.key,
    required this.accent,
    required this.brightness,
  });

  final Color accent;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final bool dark = brightness == Brightness.dark;
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const <Color>[Color(0xFF1A1917), Palette.bgDeep]
                : const <Color>[Color(0xFFFBF7EE), Palette.bgLight],
          ),
        ),
        child: Align(
          alignment: const Alignment(0, -0.85),
          child: FractionallySizedBox(
            heightFactor: 0.5,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: <Color>[
                    accent.withValues(alpha: dark ? 0.10 : 0.12),
                    accent.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fade through with a hair of scale: 220ms, no full-screen slide, and nothing
/// at all when the platform asks for less motion.
class LumenPageTransition extends PageTransitionsBuilder {
  const LumenPageTransition();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final CurvedAnimation eased = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: eased,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.985, end: 1).animate(eased),
        child: child,
      ),
    );
  }

  @override
  Duration get transitionDuration => const Duration(milliseconds: 220);
}
