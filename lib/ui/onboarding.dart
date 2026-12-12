import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import 'widgets/common.dart';

/// Onboarding: three full-screen pages, one idea each, ending in an enter
/// button. The layout is composed: a progress rail at the top, content that
/// sits on a grid rather than dead centre, and a footer that belongs to the
/// page instead of floating.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.accent,
    required this.onDone,
    required this.onLanguage,
  });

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
    _controller.nextPage(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final bool last = _page == _pageCount - 1;

    return Scaffold(
      backgroundColor: dark ? Palette.bg : Palette.bgLight,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
              child: Row(
                children: <Widget>[
                  Text(
                    'Lumen',
                    style: appText(
                      size: 15,
                      weight: FontWeight.w600,
                      color: dim,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_page + 1}/$_pageCount',
                    style: appText(size: 12.5, color: dim),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: List<Widget>.generate(_pageCount, (int i) {
                  final bool active = i <= _page;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: i == _pageCount - 1 ? 0 : 6,
                      ),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 260),
                        height: 3,
                        decoration: BoxDecoration(
                          color: active
                              ? widget.accent
                              : dim.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (int i) => setState(() => _page = i),
                children: <Widget>[
                  _WelcomePage(accent: widget.accent, fg: fg, dim: dim, l: l),
                  _LanguagePage(
                    accent: widget.accent,
                    fg: fg,
                    dim: dim,
                    l: l,
                    onSelect: widget.onLanguage,
                    current: Localizations.localeOf(context).languageCode,
                  ),
                  _ReadyPage(accent: widget.accent, fg: fg, dim: dim, l: l),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                children: <Widget>[
                  GestureDetector(
                    onTap: _next,
                    child: Container(
                      height: 54,
                      decoration: BoxDecoration(
                        color: primaryFill(widget.accent),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              last ? l.enterApp : l.next,
                              style: appText(
                                size: 16,
                                weight: FontWeight.w600,
                                color: context.c.onAccent,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              last
                                  ? Icons.check_rounded
                                  : Icons.arrow_forward_rounded,
                              size: 18,
                              color: context.c.onAccent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (!last)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: TextButton(
                        onPressed: widget.onDone,
                        child: Text(
                          l.skip,
                          style: appText(size: 13.5, color: dim),
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 44),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({
    required this.accent,
    required this.fg,
    required this.dim,
    required this.l,
  });

  final Color accent;
  final Color fg;
  final Color dim;
  final L10n l;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 56),
          AppMark(size: 96, accent: accent),
          const SizedBox(height: 34),
          Text('Lumen', style: appSerif(size: 40, color: fg, height: 1.15)),
          const SizedBox(height: 14),
          Text(
            l.onboardingWelcome,
            style: appText(size: 16, color: dim, height: 1.65),
          ),
          const SizedBox(height: 40),
          Container(height: 1, color: fg.withValues(alpha: 0.08)),
          const SizedBox(height: 26),
          _PreviewRow(
            icon: Icons.chat_bubble_outline_rounded,
            text: l.onboardingFeatureChat,
            accent: accent,
            dim: dim,
          ),
          _PreviewRow(
            icon: Icons.folder_outlined,
            text: l.onboardingFeatureWorkspace,
            accent: accent,
            dim: dim,
          ),
          _PreviewRow(
            icon: Icons.memory_outlined,
            text: l.onboardingFeatureModels,
            accent: accent,
            dim: dim,
          ),
          const Spacer(flex: 3),
        ],
      ),
    );
  }
}

class _LanguagePage extends StatelessWidget {
  const _LanguagePage({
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l.onboardingLanguageTitle,
            style: appSerif(size: 32, color: fg, height: 1.3),
          ),
          const SizedBox(height: 12),
          Text(
            l.onboardingLanguageBody,
            style: appText(size: 15, color: dim, height: 1.6),
          ),
          const SizedBox(height: 26),
          // The cards sit in the optical middle of the page instead of
          // stacking under the body text and leaving a hole above the button.
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: options.map((List<String> option) {
                final bool active = option[0] == current;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: GestureDetector(
                    onTap: () => onSelect(option[0]),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 84,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: BoxDecoration(
                        color: active
                            ? (dark
                                  ? Palette.surfaceAlt
                                  : const Color(0xFFE9E4DC))
                            : (dark ? Palette.surface : Palette.surfaceLight),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: active
                              ? accent.withValues(alpha: 0.55)
                              : (dark
                                    ? Palette.stroke
                                    : const Color(0x11000000)),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              option[1],
                              style: appText(
                                size: 17,
                                weight: active
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: fg,
                              ),
                            ),
                          ),
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: active ? 1 : 0,
                            child: Icon(
                              Icons.check_rounded,
                              size: 21,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadyPage extends StatelessWidget {
  const _ReadyPage({
    required this.accent,
    required this.fg,
    required this.dim,
    required this.l,
  });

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
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 30, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            l.onboardingReadyTitle,
            style: appSerif(size: 32, color: fg, height: 1.3),
          ),
          const SizedBox(height: 26),
          ...rows.map((List<Object> row) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: dark ? Palette.surface : Palette.surfaceLight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: dark ? Palette.stroke : const Color(0x11000000),
                      ),
                    ),
                    child: Icon(row[0] as IconData, size: 20, color: accent),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        row[1] as String,
                        style: appText(size: 15, color: dim, height: 1.55),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.icon,
    required this.text,
    required this.accent,
    required this.dim,
  });

  final IconData icon;
  final String text;
  final Color accent;
  final Color dim;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 19, color: accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: appText(size: 14.5, color: dim, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
