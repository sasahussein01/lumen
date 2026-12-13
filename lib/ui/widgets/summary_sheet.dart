import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/errors.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';

/// A short brief of a long conversation, asked for on demand. It is a sheet of
/// its own rather than a message in the chat, so asking for it never changes
/// the conversation he is reading.
class SummarySheet extends StatefulWidget {
  const SummarySheet({super.key, required this.state, required this.conv});

  final AppState state;
  final Conversation conv;

  static Future<void> show(
    BuildContext context,
    AppState state,
    Conversation conv,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext _) => SummarySheet(state: state, conv: conv),
    );
  }

  @override
  State<SummarySheet> createState() => _SummarySheetState();
}

class _SummarySheetState extends State<SummarySheet> {
  String? _summary;
  String? _error;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final String text = await widget.state.summarize(widget.conv);
      if (!mounted) return;
      setState(() {
        _summary = text.isEmpty ? null : text;
        _error = text.isEmpty ? L10nScope.of(context).summaryNothing : null;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // His words, then the reason in his words: the exception itself stays
        // out of the sheet.
        _error = '${L10nScope.of(context).summaryFailed}\n${friendlyError(e)}';
        _busy = false;
      });
    }
  }

  Future<void> _copy() async {
    final String? text = _summary;
    if (text == null) return;
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(L10nScope.of(context).copied)));
  }

  Future<void> _share() async {
    final String? text = _summary;
    if (text == null) return;
    HapticFeedback.selectionClick();
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: 'Lumen'));
    } catch (_) {
      await _copy();
    }
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = scheme.primary;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Material(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.72,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          l.summaryTitle,
                          style: appText(
                            size: 16,
                            weight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: dim,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: _body(l, ink, dim, accent),
                    ),
                  ),
                  if (!_busy && _summary != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        _Action(
                          icon: Icons.content_copy_rounded,
                          label: l.copy,
                          color: accent,
                          onTap: _copy,
                        ),
                        const SizedBox(width: 10),
                        _Action(
                          icon: Icons.ios_share_rounded,
                          label: l.shareLabel,
                          color: accent,
                          onTap: _share,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(L10n l, Color ink, Color dim, Color accent) {
    if (_busy) {
      return Row(
        children: <Widget>[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: accent),
          ),
          const SizedBox(width: 10),
          Text(l.summaryWorking, style: appText(size: 13.5, color: dim)),
        ],
      );
    }
    if (_summary != null) {
      return SelectableText(
        _summary!,
        style: appText(size: 14.5, color: ink, height: 1.7),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          _error ?? l.summaryFailed,
          style: appText(size: 13, color: dim, height: 1.6),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: _run,
          child: Container(
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Text(
              l.tryAgain,
              style: appText(
                size: 13.5,
                weight: FontWeight.w600,
                color: accent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 7),
            Text(
              label,
              style: appText(size: 13, weight: FontWeight.w600, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
