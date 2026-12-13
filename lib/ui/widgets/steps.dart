import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/safe_text.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import 'file_icons.dart';
import '../../data/reminders.dart';

/// The step row shows what happened in words a person reads, not the name of
/// the tool that did it.
String stepLabel(String action) {
  const Map<String, String> labels = <String, String>{
    'voice_note': 'بعت ريكورد بصوته',
    'reminder_set': 'ضبط التذكير',
    'reminder_list': 'راجع التذكيرات',
    'reminder_cancel': 'لغى تذكير',
    'gmail_search': 'بحث في الجيميل',
    'gmail_list_threads': 'قرأ الإيميلات',
    'gmail_get_thread': 'فتح إيميل',
    'gmail_send': 'بعت إيميل',
    'gmail_archive': 'أرشف إيميل',
    'github_repos': 'قرأ المستودعات',
    'github_search_code': 'بحث في الكود',
    'github_read_file': 'قرأ ملف',
    'github_write_file': 'كتب ملف',
  };
  final String? known = labels[action];
  if (known != null) return known;
  if (action.startsWith('web_')) {
    const Map<String, String> web = <String, String>{
      'web_find': 'دوّر على النت',
      'web_open': 'فتح الموقع',
      'web_map': 'قرأ الصفحة',
      'web_click': 'ضغط',
      'web_type': 'كتب',
      'web_submit': 'بعت الفورم',
      'web_scroll': 'نزل في الصفحة',
      'web_back': 'رجع لصفحة ورا',
      'web_signup': 'جهّز حساب',
      'web_fill_password': 'حط الباسورد',
      'web_capture_key': 'خد المفتاح',
    };
    return web[action] ?? 'اشتغل على الصفحة';
  }
  if (action.startsWith('gmail_')) return 'عملية على الجيميل';
  if (action.startsWith('github_')) return 'عملية على جيت هاب';
  return action.replaceAll('_', ' ');
}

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
    this.running,
  });

  final List<ToolStep> steps;
  final Color accent;
  final void Function(ToolStep step)? onOpenStep;

  /// The step in flight, if any: its row ticks while the work happens.
  final RunningStep? running;

  @override
  State<StepGroup> createState() => _StepGroupState();
}

class _StepGroupState extends State<StepGroup> {
  bool _open = true;

  /// When every step in the group is on the same site, the site is named once
  /// in the header instead of on every row.
  String get _site {
    final List<ToolStep> web = widget.steps
        .where((ToolStep s) => s.action.startsWith('web_'))
        .toList();
    if (web.isEmpty || web.length != widget.steps.length) return '';
    final String host = web.first.target;
    if (host.isEmpty) return '';
    for (final ToolStep s in web) {
      if (s.target != host) return '';
    }
    return host;
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final RunningStep? live = widget.running;
    final int liveMs = live == null
        ? 0
        : DateTime.now().difference(live.startedAt).inMilliseconds;
    final int totalMs =
        widget.steps.fold<int>(0, (int sum, ToolStep s) => sum + s.millis) +
        liveMs;

    // The reference look: bare rows on the page, no card, a small chevron on
    // the leading edge, the label, then the elapsed time in grey. Collapsed it
    // is one line that says how long the work took.
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Row(
                children: <Widget>[
                  AnimatedRotation(
                    turns: _open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 17,
                      color: dim,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l.stepsWorked((totalMs / 1000).round()),
                    style: appText(
                      size: 13.5,
                      weight: FontWeight.w500,
                      color: fg,
                    ),
                  ),
                  if (_site.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _site,
                        textDirection: TextDirection.ltr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appText(size: 12, color: dim),
                      ),
                    ),
                  ],
                  if (!_open && live != null) ...<Widget>[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        stepLabel(live.action),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appText(size: 12.5, color: dim),
                      ),
                    ),
                  ] else if (!_open && widget.steps.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        stepLabel(widget.steps.last.action),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appText(size: 12.5, color: dim),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Column(
                    children: <Widget>[
                      if (live != null)
                        LiveStepRow(running: live, dim: dim, fg: fg),
                      ...widget.steps.map((ToolStep step) {
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: widget.onOpenStep == null
                              ? null
                              : () => widget.onOpenStep!(step),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Padding(
                                  padding: const EdgeInsets.only(top: 1),
                                  child: Icon(
                                    step.ok
                                        ? Icons.chevron_right_rounded
                                        : Icons.error_outline_rounded,
                                    size: 16,
                                    color: step.ok
                                        ? dim
                                        : const Color(0xFFE08A7E),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: StepBody(
                                    step: step,
                                    fg: fg,
                                    dim: dim,
                                    site: _site,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  l.secondsShort((step.millis / 1000).round()),
                                  style: appText(size: 12, color: dim),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// The row for a step that is still running: the label, a quiet breathing dot
/// and a timer that ticks once a second, so the work is visible while it
/// happens instead of appearing only when it is over.
class LiveStepRow extends StatefulWidget {
  const LiveStepRow({
    super.key,
    required this.running,
    required this.fg,
    required this.dim,
  });

  final RunningStep running;
  final Color fg;
  final Color dim;

  @override
  State<LiveStepRow> createState() => _LiveStepRowState();
}

class _LiveStepRowState extends State<LiveStepRow> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int seconds = DateTime.now()
        .difference(widget.running.startedAt)
        .inSeconds;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 16,
            height: 16,
            child: Center(
              child: SizedBox(
                width: 11,
                height: 11,
                child: CircularProgressIndicator(
                  strokeWidth: 1.6,
                  color: widget.dim,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              stepLabel(widget.running.action),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: appText(
                size: 13.5,
                weight: FontWeight.w500,
                color: widget.fg,
              ),
            ),
          ),
          if (widget.running.target.isNotEmpty) ...<Widget>[
            const SizedBox(width: 6),
            FileTypeIcon(name: widget.running.target, size: 14),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                widget.running.target,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: appText(size: 12.5, color: widget.dim),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Text(
            L10nScope.of(context).secondsShort(seconds),
            style: appText(size: 12, color: widget.dim),
          ),
        ],
      ),
    );
  }
}

/// A small card that sits inside a reply: an icon tile, a title, one line of
/// reason and two pill actions. Used for the things the app did that he may
/// want to keep or undo, like a reminder it just set.
class InlineActionCard extends StatelessWidget {
  const InlineActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.line,
    required this.accent,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.note,
  });

  final IconData icon;
  final String title;
  final String line;
  final Color accent;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  /// One quiet line under the buttons, for a card whose promise needs a caveat
  /// on this phone rather than a footnote somewhere else.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: dark ? Palette.surface : Palette.surfaceLight,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dark ? Palette.stroke : const Color(0x11000000),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: appText(
                        size: 14.5,
                        weight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      line,
                      style: appText(size: 12.5, color: dim, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (primaryLabel != null || secondaryLabel != null) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                if (primaryLabel != null)
                  _Pill(
                    label: primaryLabel!,
                    onTap: onPrimary,
                    filled: true,
                    accent: accent,
                  ),
                if (primaryLabel != null && secondaryLabel != null)
                  const SizedBox(width: 8),
                if (secondaryLabel != null)
                  _Pill(
                    label: secondaryLabel!,
                    onTap: onSecondary,
                    filled: false,
                    accent: accent,
                  ),
              ],
            ),
          ],
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                note!,
                style: appText(
                  size: 11.5,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.55),
                  height: 1.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.onTap,
    required this.filled,
    required this.accent,
  });

  final String label;
  final VoidCallback? onTap;
  final bool filled;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: filled ? accent.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: filled
                ? Colors.transparent
                : (dark ? Palette.stroke : const Color(0x22000000)),
          ),
        ),
        child: Text(
          label,
          style: appText(
            size: 13,
            weight: FontWeight.w600,
            color: filled ? accent : fg,
          ),
        ),
      ),
    );
  }
}

/// The card that appears when a reminder was just set: what it will say, when
/// it will say it, and two ways out of it.
class ReminderCard extends StatefulWidget {
  const ReminderCard({
    super.key,
    required this.line,
    required this.accent,
    required this.reminderId,
    this.onCancel,
  });

  final String line;
  final Color accent;
  final int reminderId;
  final void Function(int id)? onCancel;

  @override
  State<ReminderCard> createState() => _ReminderCardState();
}

class _ReminderCardState extends State<ReminderCard> {
  bool _gone = false;

  @override
  Widget build(BuildContext context) {
    if (_gone) return const SizedBox.shrink();
    final L10n l = L10nScope.of(context);
    return InlineActionCard(
      icon: Icons.alarm_rounded,
      title: l.reminderCardTitle,
      line: widget.line,
      accent: widget.accent,
      primaryLabel: l.reminderCardOk,
      onPrimary: () => setState(() => _gone = true),
      secondaryLabel: l.reminderCardCancel,
      onSecondary: () {
        widget.onCancel?.call(widget.reminderId);
        setState(() => _gone = true);
      },
      // If Android will not allow exact alarms, the card says the truth at the
      // moment the reminder is made, not only in settings.
      note: ReminderService.instance.exactAllowed ? null : l.alertsMayBeLate,
    );
  }
}

/// A quiet confirmation line, like the reference's saved-state row.
class SavedRow extends StatelessWidget {
  const SavedRow({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color green = dark
        ? const Color(0xFF9BB783)
        : const Color(0xFF5C7A4A);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: <Widget>[
          Icon(Icons.check_rounded, size: 16, color: green),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: appText(
                size: 13,
                color: dark ? Palette.textDim : Palette.textDimLight,
              ),
            ),
          ),
        ],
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
                    // Seconds with the page's own digits: a Latin number here
                    // read as a piece of another app.
                    '${L10nScope.of(context).measured((step.millis / 1000).toStringAsFixed(2))}\u200eث',
                    style: appText(
                      size: 12.5,
                      color: dark ? Palette.textDim : Palette.textDimLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // The panel shows the file the step touched when there is one,
              // and otherwise the step's own result. It never renders an empty
              // code box, and it refuses anything that is mostly source: a
              // failure explained with someone's code inside it reads as a bug.
              Builder(
                builder: (BuildContext context) {
                  final bool hasFile = content != null && content.isNotEmpty;
                  final String detail = humanError(step.detail ?? '');
                  final bool fileIsCode = hasFile && looksLikeCode(content);
                  final String text = hasFile && !fileIsCode
                      ? content
                      : (detail.isEmpty ? 'مفيش تفاصيل إضافية.' : detail);
                  return Container(
                    constraints: const BoxConstraints(maxHeight: 300),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: dark
                          ? Palette.surfaceAlt
                          : const Color(0xFFF3EFE9),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: scheme.outline),
                    ),
                    child: SingleChildScrollView(
                      child: Directionality(
                        textDirection: hasFile && !fileIsCode
                            ? TextDirection.ltr
                            : TextDirection.rtl,
                        child: SelectableText(
                          text,
                          style: hasFile && !fileIsCode
                              ? TextStyle(
                                  fontFamily: 'JetBrainsMono',
                                  fontSize: 12.5,
                                  height: 1.55,
                                  color: dark
                                      ? Palette.text
                                      : Palette.textLight,
                                )
                              : appText(
                                  size: 13,
                                  height: 1.6,
                                  color: dark
                                      ? Palette.text
                                      : Palette.textLight,
                                ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// One step's words: what it did, and what it did it to. A host or a file name
/// long enough to be cut in half gets its own line instead of an ellipsis, so
/// the site a step opened is always readable.
class StepBody extends StatelessWidget {
  const StepBody({
    super.key,
    required this.step,
    required this.fg,
    required this.dim,
    required this.site,
  });

  final ToolStep step;
  final Color fg;
  final Color dim;
  final String site;

  bool get _hasTarget =>
      step.target.isNotEmpty &&
      !(step.action.startsWith('web_') && step.target == site);

  Widget _target() => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      if (step.action.startsWith('web_'))
        Icon(Icons.language_rounded, size: 13, color: dim)
      else
        FileTypeIcon(name: step.target, size: 13),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          step.target,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: appText(size: 12.5, color: dim),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final String label = stepLabel(step.action);
    final Widget words = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: appText(
        size: 13.5,
        weight: FontWeight.w500,
        color: step.ok ? fg : const Color(0xFFE08A7E),
      ),
    );
    if (!_hasTarget) return words;
    if (label.length + step.target.length > 24) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          words,
          Padding(padding: const EdgeInsets.only(top: 2), child: _target()),
        ],
      );
    }
    return Row(
      children: <Widget>[
        Flexible(child: words),
        const SizedBox(width: 6),
        Flexible(child: _target()),
      ],
    );
  }
}
