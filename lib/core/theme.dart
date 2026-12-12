import 'dart:ui' show FontVariation, ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'app_settings.dart';

const String kFontFamily = 'Rubik';

Color accentColorOf(AccentChoice choice) {
  switch (choice) {
    case AccentChoice.blue:
      return const Color(0xFF3B82F6);
    case AccentChoice.violet:
      return const Color(0xFF8B5CF6);
    case AccentChoice.teal:
      return const Color(0xFF14B8A6);
    case AccentChoice.amber:
      return const Color(0xFFF59E0B);
    case AccentChoice.rose:
      return const Color(0xFFF43F5E);
  }
}

GlassQuality glassQualityOf(QualityChoice choice) {
  switch (choice) {
    case QualityChoice.premium:
      return GlassQuality.premium;
    case QualityChoice.standard:
      return GlassQuality.standard;
    case QualityChoice.minimal:
      return GlassQuality.minimal;
  }
}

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
  final Color seed = accentColorOf(settings.accent);
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: seed,
    brightness: brightness,
  );
  final TextTheme base = brightness == Brightness.dark
      ? Typography.material2021().white
      : Typography.material2021().black;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: kFontFamily,
    scaffoldBackgroundColor: Colors.transparent,
    splashFactory: InkSparkle.splashFactory,
    textTheme: base.apply(fontFamily: kFontFamily, bodyColor: scheme.onSurface, displayColor: scheme.onSurface),
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brightness,
      primaryColor: seed,
      barBackgroundColor: Colors.transparent,
      textTheme: CupertinoTextThemeData(
        textStyle: appText(color: scheme.onSurface),
      ),
    ),
    pageTransitionsTheme: PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: const GlassPageTransitionsBuilder(),
        TargetPlatform.iOS: const GlassPageTransitionsBuilder(),
      },
    ),
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, elevation: 0),
  );
}

/// Rich wallpaper behind the glass chrome.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key, required this.accent, required this.brightness});

  final Color accent;
  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final bool dark = brightness == Brightness.dark;
    final List<Color> base = dark
        ? <Color>[const Color(0xFF0A0F1E), const Color(0xFF111A2E), const Color(0xFF0B1220)]
        : <Color>[const Color(0xFFF4F7FF), const Color(0xFFEAF0FC), const Color(0xFFF7F4FF)];
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: base,
            ),
          ),
        ),
        Positioned(
          top: -120,
          right: -80,
          child: _Glow(color: accent.withValues(alpha: dark ? 0.45 : 0.30), size: 320),
        ),
        Positioned(
          bottom: -140,
          left: -110,
          child: _Glow(color: accent.withValues(alpha: dark ? 0.28 : 0.20), size: 360),
        ),
        Positioned(
          top: 220,
          left: -60,
          child: _Glow(color: (dark ? const Color(0xFF22D3EE) : const Color(0xFF7DD3FC)).withValues(alpha: dark ? 0.18 : 0.22), size: 240),
        ),
      ],
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }
}
