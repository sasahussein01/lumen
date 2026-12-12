import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import 'composer.dart' show AttachmentTile;

/// The home screen's composer, built to the Claude mobile reference: one white
/// card with a soft edge, a pale pill row across the top of it, the field under
/// that, and a single row of round controls along the bottom.
///
/// Sizes are the reference's own, measured off the 1080x2400 screenshot at 3x:
/// card 24 radius and 16 margins, pill row 38 high, black voice circle 34,
/// outlined circles 29, model pill 29 high.
class HomeComposer extends StatefulWidget {
  const HomeComposer({
    super.key,
    required this.controller,
    required this.modelName,
    required this.onSend,
    required this.onStop,
    required this.onAttach,
    required this.onPickModel,
    required this.onVoice,
    required this.onDictate,
    this.attachments = const <Attachment>[],
    this.onRemoveAttachment,
    this.streaming = false,
    this.searchOn = false,
    this.onToggleSearch,
    this.listening = false,
  });

  final TextEditingController controller;
  final String modelName;
  final VoidCallback onSend;
  final VoidCallback onStop;
  final VoidCallback onAttach;
  final VoidCallback onPickModel;
  final VoidCallback onVoice;
  final VoidCallback onDictate;
  final List<Attachment> attachments;
  final void Function(Attachment attachment)? onRemoveAttachment;
  final bool streaming;
  final bool searchOn;
  final VoidCallback? onToggleSearch;
  final bool listening;

  @override
  State<HomeComposer> createState() => _HomeComposerState();
}

class _HomeComposerState extends State<HomeComposer> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  bool get _hasText => widget.controller.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final HomeColors h = HomeColors.of(Theme.of(context).brightness);
    final bool action = widget.streaming || _hasText;

    return Container(
      decoration: BoxDecoration(
        color: h.card,
        borderRadius: BorderRadius.circular(24),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: h.shadow,
            blurRadius: 24,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // The pale row across the top of the card: a live control, not a
          // banner. Tapping it turns web search on for the next message.
          GestureDetector(
            onTap: widget.onToggleSearch,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: h.pale,
                borderRadius: BorderRadius.circular(19),
              ),
              child: Row(
                children: <Widget>[
                  Text(
                    l.webSearchPill,
                    style: appText(
                      size: 12.5,
                      weight: FontWeight.w600,
                      color: h.purple,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    widget.searchOn ? l.webSearchOn : l.webSearchOff,
                    style: appText(size: 12, color: h.ink),
                  ),
                ],
              ),
            ),
          ),
          if (widget.attachments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final Attachment a in widget.attachments)
                    AttachmentTile(
                      attachment: a,
                      onRemove: () => widget.onRemoveAttachment?.call(a),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 14, 9, 0),
            child: TextField(
              controller: widget.controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              style: appText(size: 16.5, color: h.ink, height: 1.3),
              cursorColor: h.burst,
              decoration: InputDecoration.collapsed(
                hintText: l.homeComposerHint,
                hintStyle: appText(size: 16.5, color: h.grey, height: 1.3),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              // Voice: hands-free. Tap, speak, tap again and it sends.
              _Circle(
                size: 34,
                color: widget.listening ? h.burst : h.ink,
                onTap: widget.onVoice,
                semanticLabel: l.voiceMode,
                child: Icon(
                  widget.listening ? Icons.stop_rounded : Icons.graphic_eq,
                  size: 18,
                  color: h.card,
                ),
              ),
              const SizedBox(width: 10),
              // Dictation: the words land in the field for editing.
              _Circle(
                size: 29,
                color: h.pale,
                onTap: widget.onDictate,
                semanticLabel: l.dictate,
                child: Icon(
                  Icons.mic_none_rounded,
                  size: 17,
                  color: h.ink,
                ),
              ),
              const Spacer(),
              _ModelPill(
                label: widget.modelName,
                colors: h,
                onTap: widget.onPickModel,
              ),
              const SizedBox(width: 13),
              if (action)
                _Circle(
                  size: 29,
                  color: h.burst,
                  onTap: widget.streaming ? widget.onStop : widget.onSend,
                  semanticLabel: widget.streaming ? l.stop : l.send,
                  child: Icon(
                    widget.streaming
                        ? Icons.stop_rounded
                        : Icons.arrow_upward_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                )
              else
                _Circle(
                  size: 29,
                  color: h.pale,
                  onTap: widget.onAttach,
                  semanticLabel: l.attachFile,
                  child: Icon(Icons.add_rounded, size: 20, color: h.ink),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({
    required this.size,
    required this.color,
    required this.onTap,
    required this.child,
    this.semanticLabel,
  });

  final double size;
  final Color color;
  final VoidCallback onTap;
  final Widget child;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: semanticLabel,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Center(child: child),
      ),
    ),
  );
}

class _ModelPill extends StatelessWidget {
  const _ModelPill({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final HomeColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: Container(
      height: 29,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: colors.pale,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: appText(size: 13.5, color: colors.ink),
        ),
      ),
    ),
  );
}
