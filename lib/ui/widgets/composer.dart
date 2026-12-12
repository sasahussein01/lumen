import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/link_preview.dart';
import '../../data/models.dart';

/// One composer for the whole app, built on the design system's composer: a
/// surface card with a hairline border, the input inside, a round plus on the
/// leading edge, the model pill, and a send/stop circle.
///
/// Above the input sit two quieter layers: a live link card for the last URL in
/// the message (title, site and picture, GitHub included) and the attachments as
/// image tiles rather than text chips.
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
    this.searchOn = false,
    this.thinkOn = false,
    this.onSearch,
    this.onThink,
    this.onVoice,
    this.previews = const <String, Uint8List>{},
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
  final bool searchOn;
  final bool thinkOn;
  final VoidCallback? onSearch;
  final VoidCallback? onThink;
  final VoidCallback? onVoice;

  /// Ready decoded bytes per attachment path, for callers that already hold
  /// them (the screenshot harness).
  final Map<String, Uint8List> previews;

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
      searchOn: searchOn,
      thinkOn: thinkOn,
      onVoice: onVoice,
      onSearch: onSearch,
      onThink: onThink,
      banner: LinkPreviewBar(controller: controller),
      chips: <Widget>[
        for (final Attachment a in attachments)
          AttachmentTile(
            attachment: a,
            preview: previews[a.path],
            onRemove: () => onRemoveAttachment(a),
          ),
      ],
    );
  }
}

/// An attached image as a rounded thumbnail with its own dismiss control,
/// instead of a label chip.
class AttachmentTile extends StatelessWidget {
  const AttachmentTile({
    super.key,
    required this.attachment,
    required this.onRemove,
    this.preview,
  });

  final Attachment attachment;
  final VoidCallback onRemove;

  /// Decoded bytes for a preview the caller already holds (used by the
  /// screenshot harness, where file IO cannot complete mid-frame).
  final Uint8List? preview;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    final bool hasImage =
        attachment.isImage && File(attachment.path).existsSync();
    return SizedBox(
      width: 78,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  color: c.surface2,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: hasImage
                    ? (preview != null
                          ? Image.memory(
                              preview!,
                              fit: BoxFit.cover,
                              width: 78,
                              height: 78,
                            )
                          : Image.file(
                              File(attachment.path),
                              fit: BoxFit.cover,
                              width: 78,
                              height: 78,
                              errorBuilder:
                                  (
                                    BuildContext context,
                                    Object error,
                                    StackTrace? stack,
                                  ) => Icon(
                                    Icons.image_outlined,
                                    color: c.textDim,
                                    size: 24,
                                  ),
                            ))
                    : Icon(
                        Icons.insert_drive_file_outlined,
                        color: c.textDim,
                        size: 26,
                      ),
              ),
              PositionedDirectional(
                top: -7,
                end: -7,
                child: Tap(
                  onTap: onRemove,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: c.surface3,
                      shape: BoxShape.circle,
                      border: Border.all(color: c.border),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 13,
                      color: c.text,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            attachment.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.t.bodySmall?.copyWith(
              fontSize: 10.5,
              color: c.textFaint,
            ),
          ),
        ],
      ),
    );
  }
}

/// The card that appears the moment a URL is in the field. It resolves itself
/// and stays quiet: no spinner, no layout jump, just the card once it is ready.
class LinkPreviewBar extends StatefulWidget {
  const LinkPreviewBar({super.key, required this.controller});

  final TextEditingController controller;

  @override
  State<LinkPreviewBar> createState() => _LinkPreviewBarState();
}

class _LinkPreviewBarState extends State<LinkPreviewBar> {
  LinkMeta? _meta;
  String? _url;
  final Set<String> _dismissed = <String>{};

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onText);
    _onText();
  }

  @override
  void didUpdateWidget(LinkPreviewBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
      _onText();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onText);
    super.dispose();
  }

  void _onText() {
    final String? url = LinkPreview.extract(widget.controller.text);
    if (url == _url) return;
    _url = url;
    if (url == null) {
      if (mounted) setState(() => _meta = null);
      return;
    }
    final LinkMeta base = LinkPreview.fallback(url);
    if (mounted) setState(() => _meta = base);
    LinkPreview.resolve(url).then((LinkMeta meta) {
      if (!mounted || _url != url) return;
      setState(() => _meta = meta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final LinkMeta? meta = _meta;
    if (meta == null || _dismissed.contains(meta.url)) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: S.x3),
      child: AnimatedSize(
        duration: Dur.med,
        curve: Curves.easeOut,
        alignment: AlignmentDirectional.topStart,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: c.surface2,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: _PreviewArt(meta: meta),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      meta.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: meta.github
                          ? TextDirection.ltr
                          : null,
                      style: context.t.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta.host,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.t.bodySmall?.copyWith(
                        fontSize: 11,
                        color: c.textFaint,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Tap(
                onTap: () => setState(() => _dismissed.add(meta.url)),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: c.textFaint,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewArt extends StatelessWidget {
  const _PreviewArt({required this.meta});

  final LinkMeta meta;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.c;
    final Widget placeholder = Container(
      color: c.surface3,
      alignment: Alignment.center,
      child: Icon(
        meta.github ? Icons.code_rounded : Icons.public_rounded,
        size: 20,
        color: c.textDim,
      ),
    );
    final Uint8List? bytes = meta.imageBytes;
    if (bytes != null) {
      return Image.memory(bytes, fit: BoxFit.cover);
    }
    final String? image = meta.image;
    if (image == null || image.isEmpty) return placeholder;
    if (image.startsWith('/')) {
      final File file = File(image);
      if (!file.existsSync()) return placeholder;
      return Image.file(
        file,
        fit: BoxFit.cover,
        errorBuilder:
            (BuildContext context, Object error, StackTrace? stack) =>
                placeholder,
      );
    }
    return Image.network(
      image,
      fit: BoxFit.cover,
      errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
          placeholder,
      loadingBuilder:
          (BuildContext context, Widget child, ImageChunkEvent? progress) =>
              progress == null ? child : placeholder,
    );
  }
}
