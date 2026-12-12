import 'dart:ui' show FontVariation;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'app_settings.dart';

const String kFontFamily = 'SFPro';
const List<String> kFontFallback = <String>['Rubik'];

/// Warm, neutral, near-black. No blue anywhere.
class Palette {
  const Palette._();

  static const Color bg = Color(0xFF0F0E0D);
  static const Color bgDeep = Color(0xFF0A0A09);
  static const Color surface = Color(0xFF1B1A18);
  static const Color surfaceAlt = Color(0xFF232120);
  static const Color stroke = Color(0x1AFFFFFF);
  static const Color text = Color(0xFFEDE9E3);
  static const Color textDim = Color(0xFFA9A39B);
  static const Color textFaint = Color(0xFF6E6862);

  static const Color bgLight = Color(0xFFF7F5F2);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color textLight = Color(0xFF1A1917);
  static const Color textDimLight = Color(0xFF6B6660);
}

Color accentColorOf(AccentChoice choice) {
  switch (choice) {
    case AccentChoice.sand:
      return const Color(0xFFD8C3A5);
    case AccentChoice.clay:
      return const Color(0xFFC98B6B);
    case AccentChoice.amber:
      return const Color(0xFFD9A05B);
    case AccentChoice.sage:
      return const Color(0xFF9CAF88);
    case AccentChoice.rose:
      return const Color(0xFFC97B84);
  }
}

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
    fontFamily: kFontFamily,
    fontFamilyFallback: kFontFallback,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
    decoration: decoration,
    fontVariations: <FontVariation>[FontVariation('wght', weight.value.toDouble())],
  );
}

ThemeData buildAppTheme(AppSettings settings, Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  final Color accent = accentColorOf(settings.accent);
  final Color bg = dark ? Palette.bg : Palette.bgLight;
  final Color surface = dark ? Palette.surface : Palette.surfaceLight;
  final Color text = dark ? Palette.text : Palette.textLight;

  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: accent,
    brightness: brightness,
  ).copyWith(
    surface: surface,
    onSurface: text,
    primary: accent,
    onPrimary: dark ? const Color(0xFF17150F) : Colors.white,
    error: const Color(0xFFE08A7E),
    onError: const Color(0xFF1A0F0D),
    errorContainer: const Color(0xFF3A2420),
    onErrorContainer: const Color(0xFFF2D8D2),
    outline: dark ? Palette.stroke : const Color(0x14000000),
  );

  final TextTheme base = dark ? Typography.material2021().white : Typography.material2021().black;

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: kFontFamily,
    scaffoldBackgroundColor: bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textTheme: base.apply(fontFamily: kFontFamily, fontFamilyFallback: kFontFallback, bodyColor: text, displayColor: text),
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: accent,
      barBackgroundColor: Colors.transparent,
      textTheme: CupertinoTextThemeData(textStyle: appText(color: text)),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: const GlassPageTransitionsBuilder(),
        TargetPlatform.iOS: const GlassPageTransitionsBuilder(),
      },
    ),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0),
    dividerTheme: DividerThemeData(color: scheme.outline, thickness: 1, space: 1),
  );
}

/// Flat warm wallpaper. No blur layers, no filters: this is the cheapest
/// possible backdrop that still reads as depth behind the chrome.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.accent, required this.brightness});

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
                ? const <Color>[Color(0xFF141311), Palette.bgDeep]
                : const <Color>[Color(0xFFFBF9F6), Color(0xFFF0ECE6)],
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
                    accent.withValues(alpha: dark ? 0.10 : 0.14),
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

/// A flat dark card used in place of blurred glass inside scrolling content.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.color,
    this.border = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (dark ? Palette.surface : Palette.surfaceLight),
        borderRadius: BorderRadius.circular(radius),
        border: border ? Border.all(color: dark ? Palette.stroke : const Color(0x11000000)) : null,
      ),
      child: child,
    );
  }
}
