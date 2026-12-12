import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// The one page shell for the whole app: flat warm background, a slim top bar
/// with an optional title, a hairline under it, and a body. No blur, no
/// BackdropFilter: this is what keeps scrolling smooth on his phone.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.title,
    this.leading,
    this.actions,
    this.bottomBar,
    this.showTopBar = true,
    this.resizeToAvoidBottomInset = true,
    this.safeBottom = true,
    this.background,
  });

  final Widget body;
  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final Widget? bottomBar;
  final bool showTopBar;
  final bool resizeToAvoidBottomInset;

  /// Screens that sit above the keyboard pass false: the keys already cover
  /// the gesture bar, so the extra bottom inset would only float the content
  /// higher than the keys.
  final bool safeBottom;

  /// Overrides the theme's page colour for screens that carry their own canvas
  /// (the home screen uses the reference's near-white, not the palette cream).
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color bg = dark ? Palette.bg : Palette.bgLight;
    return Scaffold(
      backgroundColor: background ?? bg,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: SafeArea(
        bottom: safeBottom,
        child: Center(
          // Tablets and desktop windows get the same column, centred at a
          // readable measure instead of stretched edge to edge. On a phone the
          // column is the full width: no cap, no side margins.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width >= 720
                  ? 640
                  : double.infinity,
            ),
            child: Column(
              children: <Widget>[
                if (showTopBar)
                  _TopBar(title: title, leading: leading, actions: actions),
                Expanded(child: body),
                ?bottomBar,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({this.title, this.leading, this.actions});

  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: <Widget>[
          if (leading != null) leading! else const SizedBox(width: 8),
          Expanded(
            child: title == null
                ? const SizedBox.shrink()
                : DefaultTextStyle.merge(
                    style: appText(
                      size: 16,
                      weight: FontWeight.w600,
                      color: fg,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.center,
                      child: title!,
                    ),
                  ),
          ),
          ...?actions,
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.color,
    this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = color ?? (dark ? Palette.text : Palette.textLight);
    return Semantics(
      label: semanticLabel,
      button: true,
      child: InkResponse(
        onTap: onPressed,
        radius: 24,
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: fg.withValues(alpha: 0.07),
            shape: BoxShape.circle,
            border: Border.all(color: fg.withValues(alpha: 0.05)),
          ),
          child: Icon(
            icon,
            size: 20,
            color: onPressed == null ? fg.withValues(alpha: 0.35) : fg,
          ),
        ),
      ),
    );
  }
}

/// Inset grouped section: a header above a rounded dark block whose rows share
/// hairline dividers that start where the text starts.
class AppGroup extends StatelessWidget {
  const AppGroup({super.key, this.header, required this.children, this.footer});

  final String? header;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: 68,
            color: dark ? const Color(0x0FFFFFFF) : const Color(0x0D000000),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
            child: Text(header!, style: Theme.of(context).textTheme.bodyMedium),
          ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 20),
          decoration: BoxDecoration(
            color: dark ? Palette.surface : Palette.surfaceLight,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(
              color: dark ? Palette.stroke : const Color(0x14000000),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: rows),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
            child: Text(
              footer!,
              style: appText(
                size: 12,
                color: dark ? Palette.textFaint : Palette.textDimLight,
              ),
            ),
          ),
      ],
    );
  }
}

class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    this.icon,
    required this.label,
    this.value,
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.showChevron = false,
    this.iconColor,
  });

  final IconData? icon;
  final String label;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructive;
  final bool showChevron;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = destructive
        ? const Color(0xFFE08A7E)
        : (dark ? Palette.text : Palette.textLight);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
        child: Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              SizedBox(
                width: 26,
                child: Icon(
                  icon,
                  size: 24,
                  color: destructive
                      ? fg
                      : (iconColor ?? fg.withValues(alpha: 0.85)),
                ),
              ),
              const SizedBox(width: 16),
            ] else
              const SizedBox(width: 42),
            Expanded(
              child: Text(
                label,
                style: appText(
                  size: 17,
                  weight: FontWeight.w400,
                  color: fg,
                  height: 1.4,
                ),
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 10),
                child: Text(
                  value!,
                  style: appText(
                    size: 15,
                    color: dark ? Palette.textDim : Palette.textDimLight,
                  ),
                ),
              ),
            ?trailing,
            if (showChevron)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: Icon(
                  // Mirrored for Arabic: the disclosure arrow has to point the
                  // way the page reads, and this font draws chevron_left as a
                  // right-pointing glyph, which the frames confirmed.
                  rtl
                      ? Icons.chevron_right_rounded
                      : Icons.chevron_left_rounded,
                  size: 20,
                  color: (dark ? Palette.textFaint : Palette.textDimLight),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class AppNavBar extends StatelessWidget {
  const AppNavBar({
    super.key,
    required this.index,
    required this.onSelected,
    required this.items,
  });

  final int index;
  final ValueChanged<int> onSelected;
  final List<AppNavItem> items;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: c.surface1.withValues(alpha: .96),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: List<Widget>.generate(items.length, (int i) {
            final bool active = i == index;
            final AppNavItem item = items[i];
            return Expanded(
              child: Tap(
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                  duration: Dur.med,
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: active ? c.surface3 : Colors.transparent,
                    borderRadius: BorderRadius.circular(32),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        active ? (item.activeIcon ?? item.icon) : item.icon,
                        size: 22,
                        color: active
                            ? Theme.of(context).colorScheme.primary
                            : c.textDim,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        softWrap: false,
                        style: context.t.bodySmall?.copyWith(
                          fontSize: 10.5,
                          color: active ? c.text : c.textDim,
                          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class AppNavItem {
  const AppNavItem({required this.icon, required this.label, this.activeIcon});

  final IconData icon;
  final String label;
  final IconData? activeIcon;
}
