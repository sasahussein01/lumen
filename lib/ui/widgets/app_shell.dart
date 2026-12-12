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
  });

  final Widget body;
  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final Widget? bottomBar;
  final bool showTopBar;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color bg = dark ? Palette.bg : Palette.bgLight;
    return Scaffold(
      backgroundColor: bg,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            if (showTopBar) _TopBar(title: title, leading: leading, actions: actions),
            Expanded(child: body),
            if (bottomBar != null) bottomBar!,
          ],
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
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: dark ? Palette.stroke : const Color(0x11000000))),
      ),
      child: Row(
        children: <Widget>[
          if (leading != null) leading! else const SizedBox(width: 8),
          Expanded(
            child: title == null
                ? const SizedBox.shrink()
                : DefaultTextStyle.merge(
                    style: appText(size: 16, weight: FontWeight.w600, color: fg),
                    child: Align(alignment: AlignmentDirectional.centerStart, child: title!),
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
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, size: 22, color: onPressed == null ? fg.withValues(alpha: 0.35) : fg),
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
        rows.add(Divider(
          height: 1,
          thickness: 1,
          indent: 56,
          color: dark ? const Color(0x0FFFFFFF) : const Color(0x0D000000),
        ));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
            child: Text(
              header!.toUpperCase(),
              style: appText(
                size: 11.5,
                weight: FontWeight.w600,
                color: dark ? Palette.textFaint : Palette.textDimLight,
                letterSpacing: 0.9,
              ),
            ),
          ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: dark ? Palette.surface : Palette.surfaceLight,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: dark ? Palette.stroke : const Color(0x11000000)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: rows),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
            child: Text(
              footer!,
              style: appText(size: 12, color: dark ? Palette.textFaint : Palette.textDimLight),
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              SizedBox(
                width: 26,
                child: Icon(icon, size: 19, color: destructive ? fg : (iconColor ?? fg.withValues(alpha: 0.85))),
              ),
              const SizedBox(width: 16),
            ] else
              const SizedBox(width: 42),
            Expanded(
              child: Text(
                label,
                style: appText(size: 15, weight: FontWeight.w400, color: fg),
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 10),
                child: Text(
                  value!,
                  style: appText(
                    size: 13.5,
                    color: dark ? Palette.textDim : Palette.textDimLight,
                  ),
                ),
              ),
            if (trailing != null) trailing!,
            if (showChevron)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: Icon(
                  rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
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
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = Theme.of(context).colorScheme.primary;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
        child: Container(
          height: 76,
          decoration: BoxDecoration(
            color: dark ? Palette.surface : Palette.surfaceLight,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: dark ? Palette.stroke : const Color(0x11000000)),
          ),
          child: Row(
            children: List<Widget>.generate(items.length, (int i) {
              final bool active = i == index;
              final AppNavItem item = items[i];
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(28),
                  onTap: () => onSelected(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: active
                              ? (dark ? Palette.surfaceAlt : const Color(0xFFE9E4DC))
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              active ? item.activeIcon ?? item.icon : item.icon,
                              size: 19,
                              color: active
                                  ? (dark ? Palette.text : Palette.textLight)
                                  : (dark ? Palette.textFaint : Palette.textDimLight),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              softWrap: false,
                              style: appText(
                                size: 10,
                                height: 1.0,
                                weight: active ? FontWeight.w600 : FontWeight.w400,
                                color: active
                                    ? (dark ? Palette.text : Palette.textLight)
                                    : (dark ? Palette.textFaint : Palette.textDimLight),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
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
