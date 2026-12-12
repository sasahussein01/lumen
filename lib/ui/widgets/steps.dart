import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import 'file_icons.dart';

IconData fileIconFor(String name) {
  final String n = name.toLowerCase();
  if (n.endsWith('.html') || n.endsWith('.htm')) return Icons.html_rounded;
  if (n.endsWith('.js') || n.endsWith('.mjs')) return Icons.javascript_rounded;
  if (n.endsWith('.css')) return Icons.css_rounded;
  if (n.endsWith('.py')) return Icons.code_rounded;
  if (n.endsWith('.json')) return Icons.data_object_rounded;
  if (n.endsWith('.md')) return Icons.article_outlined;
  if (n.endsWith('.dart')) return Icons.flutter_dash_rounded;
  if (n.endsWith('.png') || n.endsWith('.jpg') || n.endsWith('.jpeg')) {
    return Icons.image_outlined;
  }
  return Icons.description_outlined;
}

/// Collapsible group of the steps the model asked for and the app executed.
class StepGroup extends StatefulWidget {
  const StepGroup({
    super.key,
    required this.steps,
    required this.accent,
    this.onOpenStep,
  });

  final List<ToolStep> steps;
  final Color accent;
  final void Function(ToolStep step)? onOpenStep;

  @override
  State<StepGroup> createState() => _StepGroupState();
}

class _StepGroupState extends State<StepGroup> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final int totalMs = widget.steps.fold<int>(
      0,
      (int sum, ToolStep s) => sum + s.millis,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        decoration: BoxDecoration(
          color: dark ? Palette.surface : Palette.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: dark ? Palette.stroke : const Color(0x11000000),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            InkWell(
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: widget.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.stepsTitle(widget.steps.length),
                        style: appText(
                          size: 14,
                          weight: FontWeight.w500,
                          color: fg,
                        ),
                      ),
                    ),
                    Text(
                      '${(totalMs / 1000).toStringAsFixed(2)}s',
                      style: appText(size: 12, color: dim),
                    ),
                    const SizedBox(width: 6),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: dim,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: _open
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              firstChild: const SizedBox(width: double.infinity),
              secondChild: Column(
                children: <Widget>[
                  Divider(
                    height: 1,
                    color: dark ? Palette.stroke : const Color(0x11000000),
                  ),
                  ...widget.steps.map((ToolStep step) {
                    return InkWell(
                      onTap: widget.onOpenStep == null
                          ? null
                          : () => widget.onOpenStep!(step),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              step.ok
                                  ? Icons.edit_outlined
                                  : Icons.error_outline_rounded,
                              size: 16,
                              color: step.ok ? dim : const Color(0xFFE08A7E),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Row(
                                children: <Widget>[
                                  Text(
                                    step.action,
                                    style: appText(
                                      size: 13.5,
                                      weight: FontWeight.w500,
                                      color: step.ok
                                          ? fg
                                          : const Color(0xFFE08A7E),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FileTypeIcon(name: step.target, size: 15),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      step.target,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: appText(size: 13, color: dim),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${(step.millis / 1000).toStringAsFixed(2)}s',
                              style: appText(size: 11.5, color: dim),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: dim,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Detail panel for one executed step: what ran, on which file, how long it
/// took, and the file's current content.
Future<void> showStepDetail(
  BuildContext context, {
  required ToolStep step,
  required String? content,
  required Color accent,
}) {
  final bool dark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: dark ? Palette.surface : Palette.surfaceLight,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext context) {
      final ColorScheme scheme = Theme.of(context).colorScheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  FileTypeIcon(name: step.target, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${step.action} ${step.target}',
                      style: appText(
                        size: 16,
                        weight: FontWeight.w600,
                        color: dark ? Palette.text : Palette.textLight,
                      ),
                    ),
                  ),
                  Text(
                    '${(step.millis / 1000).toStringAsFixed(2)}s',
                    style: appText(
                      size: 12.5,
                      color: dark ? Palette.textDim : Palette.textDimLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                constraints: const BoxConstraints(maxHeight: 300),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: dark ? Palette.surfaceAlt : const Color(0xFFF3EFE9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outline),
                ),
                child: SingleChildScrollView(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: SelectableText(
                      content ?? '',
                      style: TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 12.5,
                        height: 1.55,
                        color: dark ? Palette.text : Palette.textLight,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
