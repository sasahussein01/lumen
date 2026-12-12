import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';

IconData fileIconFor(String name) {
  final String n = name.toLowerCase();
  if (n.endsWith('.html') || n.endsWith('.htm')) return Icons.html_rounded;
  if (n.endsWith('.js') || n.endsWith('.mjs')) return Icons.javascript_rounded;
  if (n.endsWith('.css')) return Icons.css_rounded;
  if (n.endsWith('.py')) return Icons.code_rounded;
  if (n.endsWith('.json')) return Icons.data_object_rounded;
  if (n.endsWith('.md')) return Icons.article_outlined;
  if (n.endsWith('.dart')) return Icons.flutter_dash_rounded;
  if (n.endsWith('.png') || n.endsWith('.jpg') || n.endsWith('.jpeg')) return Icons.image_outlined;
  return Icons.description_outlined;
}

/// Collapsible group of the steps the model asked for and the app executed.
class StepGroup extends StatefulWidget {
  const StepGroup({super.key, required this.steps, required this.accent});

  final List<ToolStep> steps;
  final Color accent;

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
    final int totalMs = widget.steps.fold<int>(0, (int sum, ToolStep s) => sum + s.millis);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        decoration: BoxDecoration(
          color: dark ? Palette.surface : Palette.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: dark ? Palette.stroke : const Color(0x11000000)),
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
                    Icon(Icons.auto_awesome_rounded, size: 16, color: widget.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l.stepsTitle(widget.steps.length),
                        style: appText(size: 14, weight: FontWeight.w500, color: fg),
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
                      child: Icon(Icons.expand_more_rounded, size: 18, color: dim),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedCrossFade(
              duration: const Duration(milliseconds: 200),
              crossFadeState: _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              firstChild: const SizedBox(width: double.infinity),
              secondChild: Column(
                children: <Widget>[
                  Divider(height: 1, color: dark ? Palette.stroke : const Color(0x11000000)),
                  ...widget.steps.map((ToolStep step) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            step.ok ? Icons.edit_outlined : Icons.error_outline_rounded,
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
                                    color: step.ok ? fg : const Color(0xFFE08A7E),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(fileIconFor(step.target), size: 14, color: dim),
                                const SizedBox(width: 5),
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
                        ],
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
