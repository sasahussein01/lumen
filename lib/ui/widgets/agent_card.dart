import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/agent_task.dart';
import '../../data/web_agent.dart';

/// The browser while the agent is working, small, above the composer, so he can
/// watch the page change instead of staring at a spinner. Tapping it opens the
/// page full size.
class AgentCard extends StatelessWidget {
  const AgentCard({
    super.key,
    required this.step,
    required this.onCancel,
    this.paused = false,
    this.showPreview = true,
    this.stillPreview,
  });

  final String step;
  final VoidCallback onCancel;

  /// True while the run waits on him, so the card says so instead of looking
  /// like it is still working.
  final bool paused;

  /// False while the live page is inside the captcha dialog.
  final bool showPreview;

  /// A still picture instead of the live browser, for the frame test.
  final Widget? stillPreview;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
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
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: <Widget>[
                  if (paused)
                    Icon(Icons.pan_tool_alt_outlined, size: 15, color: accent)
                  else
                    SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: accent,
                      ),
                    ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      step.isEmpty ? l.agentWorking : step,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onCancel,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      l.agentCancel,
                      style: appText(size: 12, color: dim),
                    ),
                  ),
                ],
              ),
            ),
            if (showPreview)
              AgentPreview(height: 168, still: stillPreview),
          ],
        ),
      ),
    );
  }
}

/// The page itself. Kept in its own widget so the frame test can swap it for a
/// still picture instead of a live browser.
class AgentPreview extends StatefulWidget {
  const AgentPreview({super.key, this.height = 168, this.still});

  final double height;
  final Widget? still;

  @override
  State<AgentPreview> createState() => _AgentPreviewState();
}

class _AgentPreviewState extends State<AgentPreview> {
  @override
  void initState() {
    super.initState();
    if (widget.still == null) WebAgent.instance.attach();
  }

  @override
  void dispose() {
    if (widget.still == null) WebAgent.instance.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: widget.still ??
          ColoredBox(
            color: dark ? const Color(0xFF1C1A17) : const Color(0xFFF7F6F1),
            child: WebViewWidget(controller: WebAgent.instance.controller),
          ),
    );
  }
}

/// Puts the live page in front of him when a site demands a captcha or a code.
/// The run is paused, not restarted: when this closes, the agent maps the same
/// page again and carries on from the step it was on.
class AgentHumanDialog extends StatefulWidget {
  const AgentHumanDialog({
    super.key,
    required this.site,
    required this.reason,
    required this.controller,
    required this.onResume,
  });

  final String site;
  final String reason;
  final WebViewController controller;
  final Future<void> Function() onResume;

  @override
  State<AgentHumanDialog> createState() => _AgentHumanDialogState();
}

class _AgentHumanDialogState extends State<AgentHumanDialog> {
  bool _finishing = false;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

    return Dialog(
      insetPadding: const EdgeInsets.fromLTRB(12, 40, 12, 40),
      backgroundColor: dark ? Palette.bg : const Color(0xFFF4F3EE),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l.agentWaitingTitle,
                  style: appText(size: 15.5, weight: FontWeight.w700, color: ink),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.reason,
                  style: appText(size: 12.5, color: dim, height: 1.5),
                ),
                if (widget.site.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      widget.site,
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(size: 11, color: dim),
                    ),
                  ),
              ],
            ),
          ),
          Flexible(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                height: 420,
                color: dark ? const Color(0xFF1C1A17) : const Color(0xFFF7F6F1),
                child: WebViewWidget(controller: widget.controller),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    l.agentWaitingHint,
                    style: appText(size: 11.5, color: dim, height: 1.4),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _finishing
                      ? null
                      : () async {
                          setState(() => _finishing = true);
                          await widget.onResume();
                          if (!context.mounted) return;
                          Navigator.of(context).pop(true);
                        },
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  child: Text(
                    l.agentDone,
                    style: appText(
                      size: 13,
                      weight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The task that stopped when the app closed: one line, and a way to carry on
/// from the same page instead of starting the whole thing again.
class ResumeTaskStrip extends StatefulWidget {
  const ResumeTaskStrip({
    super.key,
    required this.conversationId,
    required this.onResume,
  });

  final String conversationId;

  /// Called with the words to send back into the chat.
  final void Function(String text) onResume;

  @override
  State<ResumeTaskStrip> createState() => _ResumeTaskStripState();
}

class _ResumeTaskStripState extends State<ResumeTaskStrip> {
  AgentTask? _task;

  @override
  void initState() {
    super.initState();
    AgentTasks.instance.read().then((AgentTask? t) {
      if (!mounted || t == null) return;
      if (t.conversationId != widget.conversationId) return;
      // Only something that is not the run happening right now.
      if (DateTime.now().difference(t.at).inMinutes < 1) return;
      setState(() => _task = t);
    });
  }

  @override
  Widget build(BuildContext context) {
    final AgentTask? task = _task;
    if (task == null) return const SizedBox.shrink();
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: dark ? Palette.surface : Palette.surfaceLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: dark ? Palette.stroke : const Color(0x11000000),
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.play_circle_outline_rounded, size: 18, color: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l.resumeTask(task.site),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: appText(size: 12.5, color: ink, height: 1.4),
              ),
            ),
            TextButton(
              onPressed: () {
                final String site = task.site;
                setState(() => _task = null);
                AgentTasks.instance.clear();
                widget.onResume(l.resumeAsk(site));
              },
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                l.resumeContinue,
                style: appText(
                  size: 12,
                  weight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
            IconButton(
              onPressed: () {
                setState(() => _task = null);
                AgentTasks.instance.clear();
              },
              icon: Icon(Icons.close_rounded, size: 16, color: dim),
              tooltip: l.apiKeysDelete,
            ),
          ],
        ),
      ),
    );
  }
}
