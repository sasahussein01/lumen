import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'l10n.dart';

import 'tokens.dart';

/// The component kit from docs/premium-flutter-design-system.md (Part C5/C6).
/// Screens are built from these widgets only.

/// Cheap staggered entrance. Wrap each list item: Reveal(index: i, child: ...)
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + index * 70),
      curve: Curves.easeOutCubic,
      builder: (BuildContext _, double v, Widget? w) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: w),
      ),
      child: child,
    );
  }
}

/// Tap feedback: scale .97 + haptic
class Tap extends StatefulWidget {
  const Tap({super.key, required this.child, this.onTap, this.radius = R.pill});

  final Widget child;
  final VoidCallback? onTap;
  final double radius;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (TapDownDetails _) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (TapUpDetails _) => setState(() => _down = false),
      onTap: widget.onTap == null
          ? null
          : () {
              Feedback.forTap(context);
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: _down ? .97 : 1,
        duration: Dur.fast,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(S.x5),
    this.radius = R.xl,
    this.color,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface1,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.border),
      ),
      child: child,
    );
  }
}

enum PillKind { primary, dark, ghost }

class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.kind = PillKind.primary,
    this.expanded = true,
    this.loading = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final PillKind kind;
  final bool expanded;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    final (Color bg, Color fg, Color side) = switch (kind) {
      PillKind.primary => (c.accent, c.onAccent, Colors.transparent),
      PillKind.dark => (c.text, c.bg, Colors.transparent),
      PillKind.ghost => (Colors.transparent, c.text, c.border),
    };
    final Widget child = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        if (loading)
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else ...<Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 20, color: fg),
            const SizedBox(width: S.x2),
          ],
          Text(label, style: context.t.labelLarge?.copyWith(color: fg)),
        ],
      ],
    );
    return Opacity(
      opacity: onPressed == null ? .45 : 1,
      child: Tap(
        onTap: loading ? null : onPressed,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: S.x6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(R.pill),
            border: Border.all(color: side),
          ),
          child: child,
        ),
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 48,
    this.filled = true,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final bool filled;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return Tooltip(
      message: tooltip ?? '',
      child: Tap(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? c.surface3 : Colors.transparent,
          ),
          child: Icon(icon, size: 22, color: c.text),
        ),
      ),
    );
  }
}

class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
    this.onDelete,
    this.mono = false,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final bool mono;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    final Color fg = selected ? c.accent : c.textDim;
    return Tap(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsetsDirectional.only(start: 14, end: 14),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.surface3,
          borderRadius: BorderRadius.circular(R.pill),
          border: Border.all(color: selected ? Colors.transparent : c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style:
                  (mono
                          ? const TextStyle(fontFamily: 'JetBrainsMono')
                          : context.t.bodyMedium)
                      ?.copyWith(color: fg, fontSize: 14),
            ),
            if (onDelete != null) ...<Widget>[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onDelete,
                child: Icon(Icons.close_rounded, size: 18, color: fg),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Settings: label above + rounded group with inset hairlines
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    final List<Widget> rows = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          Divider(height: 1, indent: 68, endIndent: 20, color: c.border),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (title != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 8, bottom: 10),
            child: Text(title!, style: context.t.bodyMedium),
          ),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.surface1,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: c.border),
          ),
          child: Column(children: rows),
        ),
      ],
    );
  }
}

class SettingsTile extends StatelessWidget {
  const SettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.showChevron = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: S.x5, vertical: 18),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 26, color: c.text),
            const SizedBox(width: S.x5),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: context.t.bodyLarge),
                  if (subtitle != null)
                    Text(subtitle!, style: context.t.bodyMedium),
                ],
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Text(value!, style: context.t.bodyMedium),
              ),
            if (trailing != null)
              trailing!
            else if (showChevron && onTap != null)
              Icon(Icons.chevron_right, color: c.textDim),
          ],
        ),
      ),
    );
  }
}

/// Toggle card like "System Dynamic Colors": title + description + switch
class ToggleCard extends StatelessWidget {
  const ToggleCard({
    super.key,
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: R.xxl,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: context.t.titleMedium),
                const SizedBox(height: 4),
                Text(description, style: context.t.bodyMedium),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// Named color theme row (swatch + name + check)
class SwatchTile extends StatelessWidget {
  const SwatchTile({
    super.key,
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: S.x5, vertical: 16),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: color.withValues(alpha: .35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: S.x5),
            Expanded(child: Text(name, style: context.t.bodyLarge)),
            AnimatedOpacity(
              opacity: selected ? 1 : 0,
              duration: Dur.fast,
              child: Icon(Icons.check_rounded, color: c.accent),
            ),
          ],
        ),
      ),
    );
  }
}

/// Floating bottom navigation pill
class NavItem {
  const NavItem(this.icon, this.label);

  final IconData icon;
  final String label;
}

class FloatingNavPill extends StatelessWidget {
  const FloatingNavPill({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
  });

  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: c.surface1.withValues(alpha: .96),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: c.border),
        ),
        child: Row(
          children: <Widget>[
            for (int i = 0; i < items.length; i++)
              Expanded(
                child: Tap(
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: Dur.med,
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: i == index ? c.surface3 : Colors.transparent,
                      borderRadius: BorderRadius.circular(32),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          items[i].icon,
                          size: 24,
                          color: i == index ? c.text : c.textDim,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          items[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          softWrap: false,
                          style: context.t.bodySmall?.copyWith(
                            color: i == index ? c.text : c.textDim,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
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

/// Composer: input, plus / model pill / send-stop
class KitComposer extends StatefulWidget {
  const KitComposer({
    super.key,
    required this.onSend,
    this.onStop,
    this.busy = false,
    this.hint = '',
    this.modelLabel,
    this.onModelTap,
    this.onAttach,
    this.chips = const <Widget>[],
    this.banner,
    this.controller,
    this.autofocus = false,
    this.searchOn = false,
    this.thinkOn = false,
    this.onSearch,
    this.onThink,
    this.onVoice,
  });

  final ValueChanged<String> onSend;
  final VoidCallback? onStop;
  final VoidCallback? onModelTap;
  final VoidCallback? onAttach;
  final bool busy;
  final String hint;
  final String? modelLabel;
  final List<Widget> chips;
  final Widget? banner;
  final TextEditingController? controller;
  final bool autofocus;
  final bool searchOn;
  final bool thinkOn;
  final VoidCallback? onSearch;
  final VoidCallback? onThink;
  final VoidCallback? onVoice;

  @override
  State<KitComposer> createState() => _KitComposerState();
}

class _KitComposerState extends State<KitComposer> {
  late final TextEditingController _ctrl =
      widget.controller ?? TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onChange);
    _focus.addListener(_onChange);
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onChange);
    _focus.removeListener(_onChange);
    if (widget.controller == null) _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _can => _ctrl.text.trim().isNotEmpty;

  void _send() {
    if (!_can) return;
    HapticFeedback.lightImpact();
    widget.onSend(_ctrl.text.trim());
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    final Color sendBg = widget.busy ? c.text : (_can ? c.accent : c.surface3);
    final Color sendFg = widget.busy ? c.bg : (_can ? c.onAccent : c.textFaint);
    return AnimatedContainer(
      duration: Dur.med,
      curve: Curves.easeOut,
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: _focus.hasFocus ? c.accent.withValues(alpha: .5) : c.border,
          width: _focus.hasFocus ? 1.5 : 1,
        ),
        boxShadow: c.dark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x14141408),
                  blurRadius: 28,
                  offset: Offset(0, 10),
                ),
              ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (widget.banner != null)
            Padding(
              padding: const EdgeInsets.only(bottom: S.x3),
              child: widget.banner,
            ),
          if (widget.chips.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 2),
              child: Wrap(spacing: 8, runSpacing: 8, children: widget.chips),
            ),
          TextField(
            controller: _ctrl,
            focusNode: _focus,
            minLines: 1,
            maxLines: 6,
            autofocus: widget.autofocus,
            textInputAction: TextInputAction.newline,
            style: context.t.bodyLarge,
            decoration: InputDecoration.collapsed(
              hintText: widget.hint,
              hintStyle: context.t.bodyLarge?.copyWith(color: c.textFaint),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              RoundIconButton(
                icon: Icons.add_rounded,
                onTap: widget.onAttach,
                size: 40,
              ),
              if (widget.onVoice != null) ...<Widget>[
                const SizedBox(width: 6),
                RoundIconButton(
                  icon: Icons.mic_none_rounded,
                  onTap: widget.onVoice,
                  size: 40,
                ),
              ],
              const Spacer(),
              _TogglePill(
                icon: Icons.public_rounded,
                label: L10nScope.of(context).searchLabel,
                on: widget.searchOn,
                onTap: widget.onSearch,
              ),
              const SizedBox(width: 6),
              _TogglePill(
                icon: Icons.psychology_alt_outlined,
                label: L10nScope.of(context).thinkLabel,
                on: widget.thinkOn,
                onTap: widget.onThink,
              ),
              const SizedBox(width: 8),
              Tap(
                onTap: widget.busy ? widget.onStop : (_can ? _send : null),
                child: AnimatedContainer(
                  duration: Dur.med,
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: sendBg,
                    shape: BoxShape.circle,
                  ),
                  child: AnimatedSwitcher(
                    duration: Dur.fast,
                    child: Icon(
                      widget.busy
                          ? Icons.stop_rounded
                          : Icons.arrow_upward_rounded,
                      key: ValueKey<bool>(widget.busy),
                      color: sendFg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Collapsible tool/steps trace
enum StepStatus { running, done, failed }

class TraceStep {
  const TraceStep({
    required this.icon,
    required this.label,
    this.duration,
    this.status = StepStatus.done,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? duration;
  final StepStatus status;
  final VoidCallback? onTap;
}

class StepTrace extends StatefulWidget {
  const StepTrace({
    super.key,
    required this.title,
    required this.steps,
    this.initiallyOpen = true,
  });

  final String title;
  final List<TraceStep> steps;
  final bool initiallyOpen;

  @override
  State<StepTrace> createState() => _StepTraceState();
}

class _StepTraceState extends State<StepTrace> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Tap(
          onTap: () => setState(() => _open = !_open),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                widget.title,
                style: context.t.bodyLarge?.copyWith(color: c.text),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: _open ? .5 : 0,
                duration: Dur.med,
                child: Icon(
                  Icons.expand_more_rounded,
                  size: 20,
                  color: c.textDim,
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: Dur.med,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _open
              ? Padding(
                  padding: const EdgeInsets.only(top: S.x3),
                  child: Column(
                    children: <Widget>[
                      for (final TraceStep s in widget.steps)
                        InkWell(
                          onTap: s.onTap,
                          borderRadius: BorderRadius.circular(R.sm),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            child: Row(
                              children: <Widget>[
                                s.status == StepStatus.running
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: c.accent,
                                        ),
                                      )
                                    : Icon(
                                        s.icon,
                                        size: 20,
                                        color: s.status == StepStatus.failed
                                            ? c.danger
                                            : c.textDim,
                                      ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    s.label,
                                    style: context.t.bodyMedium?.copyWith(
                                      color: s.status == StepStatus.failed
                                          ? c.danger
                                          : c.textDim,
                                    ),
                                  ),
                                ),
                                if (s.status == StepStatus.failed)
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      end: 8,
                                    ),
                                    child: Icon(
                                      Icons.cancel_outlined,
                                      size: 16,
                                      color: c.danger,
                                    ),
                                  ),
                                if (s.duration != null)
                                  Text(s.duration!, style: context.t.bodySmall),
                                if (s.onTap != null)
                                  Icon(
                                    Icons.chevron_right,
                                    size: 18,
                                    color: c.textFaint,
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Code / result box (always LTR, mono)
class CodeBox extends StatelessWidget {
  const CodeBox(this.text, {super.key, this.onCopy});

  final String text;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(S.x4),
        decoration: BoxDecoration(
          color: c.surface2,
          borderRadius: BorderRadius.circular(R.md),
          border: Border.all(color: c.border),
        ),
        child: SelectableText(
          text,
          style: const TextStyle(
            fontFamily: 'JetBrainsMono',
            fontSize: 13.5,
            height: 1.5,
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet for step details: label + code box sections
Future<void> showDetailSheet(
  BuildContext context, {
  required IconData icon,
  required String title,
  String? duration,
  required List<(String, String)> sections,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(S.x5, 0, S.x5, S.x5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 20),
                const SizedBox(width: 10),
                Text(title, style: ctx.t.titleMedium),
                const SizedBox(width: 8),
                if (duration != null) Text(duration, style: ctx.t.bodySmall),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            for (final (String label, String code) in sections) ...<Widget>[
              const SizedBox(height: S.x4),
              Text(label, style: ctx.t.bodySmall),
              const SizedBox(height: 8),
              CodeBox(code),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Onboarding step dots: active dot is a longer pill
class StepDots extends StatelessWidget {
  const StepDots({super.key, required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (int i = 0; i < count; i++)
          AnimatedContainer(
            duration: Dur.med,
            curve: Curves.easeOutCubic,
            margin: const EdgeInsetsDirectional.only(end: 8),
            width: i == index ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == index ? c.text : c.surface3,
              borderRadius: BorderRadius.circular(R.pill),
            ),
          ),
      ],
    );
  }
}

/// Empty state with the tinted-circle fallback (no bundled Lottie yet).
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    final Widget fallback = Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
      child: Icon(icon, size: 40, color: c.accent),
    );
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(S.x7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(width: 180, height: 180, child: Center(child: fallback)),
            const SizedBox(height: S.x4),
            Text(
              title,
              style: context.t.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: context.t.bodyMedium,
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null) ...<Widget>[
              const SizedBox(height: S.x6),
              PillButton(
                label: actionLabel!,
                onPressed: onAction,
                expanded: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Skeleton shimmer block (loading)
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 16, this.width, this.radius = R.sm});

  final double height;
  final double radius;
  final double? width;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return AnimatedBuilder(
      animation: _a,
      builder: (BuildContext _, Widget? _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(c.surface2, c.surface3, _a.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Header / greeting piece
class Greeting extends StatelessWidget {
  const Greeting({super.key, required this.title, this.subtitle, this.mark});

  final String title;
  final String? subtitle;
  final Widget? mark;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (mark != null) ...<Widget>[mark!, const SizedBox(height: S.x5)],
        Text(
          title,
          textAlign: TextAlign.center,
          style: context.t.displayMedium,
        ),
        if (subtitle != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            subtitle!,
            textAlign: TextAlign.center,
            style: context.t.bodyMedium,
          ),
        ],
      ],
    );
  }
}


/// One of the composer's two switches: quiet when off, accent when on.
class _TogglePill extends StatelessWidget {
  const _TogglePill({
    required this.icon,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    return Tap(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: AnimatedContainer(
        duration: Dur.fast,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: on ? c.accent.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(R.pill),
          border: Border.all(
            color: on ? c.accent.withValues(alpha: 0.45) : c.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: on ? c.accent : c.textDim),
            const SizedBox(width: 5),
            Text(
              label,
              style: context.t.bodySmall?.copyWith(
                fontSize: 12,
                color: on ? c.accent : c.textDim,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
