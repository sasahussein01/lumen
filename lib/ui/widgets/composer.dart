import 'dart:io';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/l10n.dart';
import '../../data/models.dart';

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

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: GlassContainer(
        shape: const LiquidRoundedSuperellipse(borderRadius: 28),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (attachments.isNotEmpty)
              SizedBox(
                height: 70,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: attachments.length,
                  separatorBuilder: (BuildContext context, int index) => const SizedBox(width: 8),
                  itemBuilder: (BuildContext context, int index) => _AttachmentChip(
                    attachment: attachments[index],
                    scheme: scheme,
                    onRemove: () => onRemoveAttachment(attachments[index]),
                  ),
                ),
              ),
            GlassTextField(
              controller: controller,
              placeholder: hintText ?? l.typeMessage,
              minLines: 1,
              maxLines: 6,
              textInputAction: TextInputAction.newline,
              surfaceStyle: GlassSurfaceStyle.solid,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: const LiquidRoundedSuperellipse(borderRadius: 20),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                GlassButton(
                  icon: Icon(Icons.memory_rounded, size: 16, color: accent),
                  label: modelName,
                  size: GlassButtonSize.small,
                  style: GlassButtonStyle.filled,
                  surfaceStyle: GlassSurfaceStyle.solid,
                  onTap: onPickModel,
                ),
                const Spacer(),
                GlassIconButton(
                  icon: const Icon(Icons.add_rounded, size: 20),
                  onPressed: onAttach,
                  buttonSize: GlassButtonSize.small,
                  surfaceStyle: GlassSurfaceStyle.solid,
                  semanticLabel: l.attachImage,
                ),
                const SizedBox(width: 6),
                GlassIconButton(
                  icon: Icon(streaming ? Icons.stop_rounded : Icons.arrow_upward_rounded, size: 20),
                  onPressed: streaming ? onStop : onSend,
                  style: GlassButtonStyle.prominent,
                  buttonSize: GlassButtonSize.small,
                  tintColor: accent,
                  semanticLabel: streaming ? l.stop : l.send,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({
    required this.attachment,
    required this.scheme,
    required this.onRemove,
  });

  final Attachment attachment;
  final ColorScheme scheme;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final bool isImage = attachment.isImage && File(attachment.path).existsSync();
    return Stack(
      children: <Widget>[
        Container(
          width: 70,
          height: 70,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: scheme.onSurface.withValues(alpha: 0.06),
          ),
          clipBehavior: Clip.antiAlias,
          child: isImage
              ? Image.file(File(attachment.path), fit: BoxFit.cover)
              : Center(
                  child: Icon(
                    Icons.insert_drive_file_outlined,
                    size: 26,
                    color: scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.close_rounded, size: 12, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
