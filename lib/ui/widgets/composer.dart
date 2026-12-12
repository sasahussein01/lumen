import 'package:flutter/material.dart';

import '../../core/kit.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';

/// One composer for the whole app, built on the design system's composer:
/// a surface card at radius 32 with a hairline border, the input inside, a round
/// plus on the leading edge, the model pill, and a send/stop circle. Attachments
/// ride above the input as chips with their own dismiss control.
class Composer extends StatelessWidget {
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

  /// Kept for call sites that pass the current accent; the kit composer takes
  /// its accent from the theme extension.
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
  Widget build(BuildContext context) {
    return KitComposer(
      controller: controller,
      busy: streaming,
      hint: hintText ?? L10nScope.of(context).composerHint,
      modelLabel: modelName,
      onModelTap: onPickModel,
      onAttach: onAttach,
      autofocus: autofocus,
      onSend: (String _) => onSend(),
      onStop: onStop,
      chips: <Widget>[
        for (final Attachment a in attachments)
          AppChip(
            label: a.name,
            icon: a.isImage ? Icons.image_outlined : Icons.attach_file_rounded,
            onDelete: () => onRemoveAttachment(a),
          ),
      ],
    );
  }
}
