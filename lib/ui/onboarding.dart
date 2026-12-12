import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import 'widgets/common.dart';

/// Onboarding: swipeable full-screen pages, one idea each, ending in an enter
/// button. Flat surfaces, warm palette, same type as the rest of the app.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key, required this.accent, required this.onDone, required this.onLanguage});

  final Color accent;
  final VoidCallback onDone;
  final ValueChanged<String> onLanguage;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _controller = PageController();
  int _page = 0;

  static const int _pageCount = 3;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page >= _pageCount - 1) {
      widget.onDone();
      return;
    }
    _controller.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;

    return Scaffold(
      backgroundColor: dark ? Palette.bg : Palette.bgLight,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List<Widget>.generate(_pageCount, (int i) {
                final bool active = i == _page;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 22 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: active ? widget.accent : dim.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (int i) => setState(() => _page = i),
                children: <Widget>[
                  _Welcome(accent: widget.accent, fg: fg, dim: dim, l: l),
                  _Language(
                    accent: widget.accent,
                    fg: fg,
                    dim: dim,
                    l: l,
                    onSelect: widget.onLanguage,
                    current: Localizations.localeOf(context).languageCode,
                  ),
                  _Ready(accent: widget.accent, fg: fg, dim: dim, l: l),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
              child: GestureDetector(
                onTap: _next,
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(
                    color: widget.accent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(
                    child: Text(
                      _page >= _pageCount - 1 ? l.enterApp : l.next,
                      style: appText(
                        size: 16,
                        weight: FontWeight.w600,
                        color: dark ? const Color(0xFF17150F) : Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageFrame extends StatelessWidget {
  const _PageFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.fromLTRB(22, 10, 22, 10), child: child);
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.accent, required this.fg, required this.dim, required this.l});

  final Color accent;
  final Color fg;
  final Color dim;
  final L10n l;

  @override
  Widget build(BuildContext context) {
    return _PageFrame(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          AppMark(size: 96, accent: accent),
          const SizedBox(height: 28),
          Text('Lumen', style: appText(size: 34, weight: FontWeight.w600, color: fg, letterSpacing: -0.8)),
          const SizedBox(height: 12),
          Text(
            l.onboardingWelcome,
            textAlign: TextAlign.center,
            style: appText(size: 15, color: dim, height: 1.55),
          ),
        ],
      ),
    );
  }
}

class _Language extends StatelessWidget {
  const _Language({
    required this.accent,
    required this.fg,
    required this.dim,
    required this.l,
    required this.onSelect,
    required this.current,
  });

  final Color accent;
  final Color fg;
  final Color dim;
  final L10n l;
  final ValueChanged<String> onSelect;
  final String current;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final List<List<String>> options = <List<String>>[
      <String>['ar', 'العربية'],
      <String>['en', 'English'],
    ];
    return _PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 26),
          Text(l.onboardingLanguageTitle, style: appText(size: 24, weight: FontWeight.w600, color: fg)),
          const SizedBox(height: 8),
          Text(l.onboardingLanguageBody, style: appText(size: 14, color: dim, height: 1.5)),
          const SizedBox(height: 22),
          ...options.map((List<String> option) {
            final bool active = option[0] == current;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: GestureDetector(
                onTap: () => onSelect(option[0]),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 58,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    color: active ? (dark ? Palette.surfaceAlt : const Color(0xFFE9E4DC)) : (dark ? Palette.surface : Palette.surfaceLight),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: dark ? Palette.stroke : const Color(0x11000000)),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          option[1],
                          style: appText(
                            size: 16,
                            weight: active ? FontWeight.w600 : FontWeight.w400,
                            color: fg,
                          ),
                        ),
                      ),
                      if (active) Icon(Icons.check_rounded, size: 20, color: accent),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _Ready extends StatelessWidget {
  const _Ready({required this.accent, required this.fg, required this.dim, required this.l});

  final Color accent;
  final Color fg;
  final Color dim;
  final L10n l;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final List<List<Object>> rows = <List<Object>>[
      <Object>[Icons.chat_bubble_outline_rounded, l.onboardingFeatureChat],
      <Object>[Icons.folder_outlined, l.onboardingFeatureWorkspace],
      <Object>[Icons.memory_outlined, l.onboardingFeatureModels],
    ];
    return _PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 26),
          Text(l.onboardingReadyTitle, style: appText(size: 24, weight: FontWeight.w600, color: fg)),
          const SizedBox(height: 18),
          ...rows.map((List<Object> row) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: dark ? Palette.surface : Palette.surfaceLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: dark ? Palette.stroke : const Color(0x11000000)),
                    ),
                    child: Icon(row[0] as IconData, size: 19, color: accent),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Text(row[1] as String, style: appText(size: 14.5, color: dim, height: 1.4))),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
