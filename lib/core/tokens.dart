import 'package:flutter/material.dart';

/// Design tokens. Copied from docs/premium-flutter-design-system.md (Part C1)
/// and not to be restyled. Screens must use these, never raw numbers.
class R {
  static const double xs = 8,
      sm = 12,
      md = 16,
      lg = 24,
      xl = 28,
      xxl = 32,
      pill = 999;
}

class S {
  static const double x1 = 4,
      x2 = 8,
      x3 = 12,
      x4 = 16,
      x5 = 20,
      x6 = 24,
      x7 = 32,
      x8 = 48;
}

class Dur {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration med = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 520);
}

double _contrast(Color a, Color b) {
  final double la = a.computeLuminance(), lb = b.computeLuminance();
  return (la > lb ? la + .05 : lb + .05) / (la > lb ? lb + .05 : la + .05);
}

/// Text on an accent fill: whichever of near-black or white actually reads.
Color _onColor(Color accent) =>
    _contrast(accent, const Color(0xFF111111)) >=
        _contrast(accent, Colors.white)
    ? const Color(0xFF111111)
    : Colors.white;

@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.border,
    required this.text,
    required this.textDim,
    required this.textFaint,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.success,
    required this.danger,
    required this.warn,
    required this.warnBg,
    required this.bubbleA,
    required this.bubbleB,
    required this.dark,
  });

  final Color bg,
      surface1,
      surface2,
      surface3,
      border,
      text,
      textDim,
      textFaint;
  final Color accent,
      onAccent,
      accentSoft,
      success,
      danger,
      warn,
      warnBg,
      bubbleA,
      bubbleB;
  final bool dark;

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  /// warm=true -> paper/charcoal, warm=false -> mist/midnight
  static AppColors make({
    required Brightness brightness,
    required Color accent,
    bool warm = true,
  }) {
    final bool dark = brightness == Brightness.dark;
    final List<int> p = dark
        ? (warm
              ? const <int>[
                  0xFF141413,
                  0xFF262422,
                  0xFF33302C,
                  0xFF3E3A35,
                  0xFFF4F0E8,
                  0xFFB6B0A6,
                  0xFF8D877E,
                ]
              : const <int>[
                  0xFF0A0C10,
                  0xFF12151B,
                  0xFF181C24,
                  0xFF212631,
                  0xFFE8EAF0,
                  0xFF9AA1B0,
                  0xFF646B7A,
                ])
        : (warm
              ? const <int>[
                  0xFFF4F3EE,
                  0xFFFFFFFF,
                  0xFFECEAE3,
                  0xFFE3E0D7,
                  0xFF1A1915,
                  0xFF6B675E,
                  0xFF9A968C,
                ]
              : const <int>[
                  0xFFF1F3F8,
                  0xFFFFFFFF,
                  0xFFEAEDF3,
                  0xFFDFE3EC,
                  0xFF0F172A,
                  0xFF4B5468,
                  0xFF8089A0,
                ]);
    final Color text = Color(p[4]);
    return AppColors(
      bg: Color(p[0]),
      surface1: Color(p[1]),
      surface2: Color(p[2]),
      surface3: Color(p[3]),
      text: text,
      textDim: Color(p[5]),
      textFaint: Color(p[6]),
      border: text.withValues(alpha: .08),
      accent: accent,
      onAccent: _onColor(accent),
      accentSoft: accent.withValues(alpha: dark ? .18 : .12),
      success: dark ? const Color(0xFF34C38F) : const Color(0xFF22A06B),
      danger: dark ? const Color(0xFFF0625A) : const Color(0xFFD6453D),
      warn: dark ? const Color(0xFFF5A524) : const Color(0xFFB7791F),
      warnBg: dark ? const Color(0xFF3A2A10) : const Color(0xFFFFF4E0),
      bubbleA: dark ? const Color(0xFF1B2A8C) : const Color(0xFF2B3FD0),
      bubbleB: dark ? const Color(0xFF0C1260) : const Color(0xFF1A2A9E),
      dark: dark,
    );
  }

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      bg: l(bg, other.bg),
      surface1: l(surface1, other.surface1),
      surface2: l(surface2, other.surface2),
      surface3: l(surface3, other.surface3),
      border: l(border, other.border),
      text: l(text, other.text),
      textDim: l(textDim, other.textDim),
      textFaint: l(textFaint, other.textFaint),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      accentSoft: l(accentSoft, other.accentSoft),
      success: l(success, other.success),
      danger: l(danger, other.danger),
      warn: l(warn, other.warn),
      warnBg: l(warnBg, other.warnBg),
      bubbleA: l(bubbleA, other.bubbleA),
      bubbleB: l(bubbleB, other.bubbleB),
      dark: t < .5 ? dark : other.dark,
    );
  }
}

extension Ctx on BuildContext {
  AppColors get c => AppColors.of(this);
  TextTheme get t => Theme.of(this).textTheme;
}
