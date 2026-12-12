import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';

/// Composer shaped like the reference: one large rounded dark field with the
/// placeholder inside, a plus and a grid on the leading edge, and the model
/// selector with a waveform on the trailing edge. Flat surfaces only.
class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.controller,
    required this.accent,
    required this.modelName,
    required this.onSend,
    required this.onStop,
    required this.onAttach,
    required this.onPickModel,
    required this.attachments,
    required this.onRemoveAttachment,
    this.streaming = false,
    this.hintText,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final Color accent;
  final String modelName;
  final VoidCallback onSend;
  final VoidCallback onStop;
  final VoidCallback onAttach;
  final VoidCallback onPickModel;
  final List<Attachment> attachments;
  final void Function(Attachment attachment) onRemoveAttachment;
  final bool streaming;
  final String? hintText;
  final bool autofocus;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _hasText = widget.controller.text.trim().isNotEmpty;
    widget.controller.addListener(_onText);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() {
    final bool has = widget.controller.text.trim().isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Container(
        decoration: BoxDecoration(
          color: dark ? Palette.surface : Palette.surfaceLight,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: dark ? Palette.stroke : const Color(0x11000000),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (widget.attachments.isNotEmpty)
              SizedBox(
                height: 66,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  itemCount: widget.attachments.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const SizedBox(width: 8),
                  itemBuilder: (BuildContext context, int index) {
                    final Attachment a = widget.attachments[index];
                    return Stack(
                      children: <Widget>[
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: dark
                                ? Palette.surfaceAlt
                                : const Color(0xFFEFEAE3),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: a.isImage && File(a.path).existsSync()
                              ? Image.file(File(a.path), fit: BoxFit.cover)
                              : Icon(
                                  Icons.insert_drive_file_outlined,
                                  size: 22,
                                  color: dim,
                                ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: () => widget.onRemoveAttachment(a),
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
              child: TextField(
                controller: widget.controller,
                autofocus: widget.autofocus,
                minLines: 1,
                maxLines: 8,
                cursorColor: widget.accent,
                style: appText(size: 16.5, color: fg, height: 1.45),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: widget.hintText ?? l.typeMessage,
                  hintStyle: appText(
                    size: 16.5,
                    color: dim.withValues(alpha: 0.85),
                  ),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            Row(
              children: <Widget>[
                _RoundIcon(
                  icon: Icons.add_rounded,
                  onTap: widget.onAttach,
                  color: fg,
                  dark: dark,
                  semanticLabel: l.attachImage,
                ),
                const SizedBox(width: 2),
                _RoundIcon(
                  icon: Icons.grid_view_rounded,
                  onTap: widget.onPickModel,
                  color: fg.withValues(alpha: 0.75),
                  dark: dark,
                  semanticLabel: l.selectModel,
                ),
                const Spacer(),
                if (widget.streaming || _hasText)
                  GestureDetector(
                    onTap: widget.streaming ? widget.onStop : widget.onSend,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: widget.streaming
                            ? Palette.surfaceAlt
                            : widget.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        widget.streaming
                            ? Icons.stop_rounded
                            : Icons.arrow_upward_rounded,
                        size: 20,
                        color: widget.streaming
                            ? fg
                            : (dark ? const Color(0xFF17150F) : Colors.white),
                      ),
                    ),
                  )
                else ...<Widget>[
                  GestureDetector(
                    onTap: widget.onPickModel,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      child: Text(
                        widget.modelName.isEmpty
                            ? l.selectModel
                            : widget.modelName,
                        style: appText(
                          size: 13.5,
                          weight: FontWeight.w500,
                          color: dim,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, right: 6),
                    child: Icon(Icons.graphic_eq_rounded, size: 18, color: dim),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.icon,
    required this.onTap,
    required this.color,
    required this.dark,
    this.semanticLabel,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final bool dark;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      button: true,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: dark ? Palette.surfaceAlt : const Color(0xFFEFEAE3),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 19, color: color),
        ),
      ),
    );
  }
}
