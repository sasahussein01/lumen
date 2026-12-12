import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'widgets/app_shell.dart';
import 'widgets/common.dart';
import 'widgets/composer.dart';
import 'widgets/markdown_view.dart';
import 'widgets/steps.dart';
import 'widgets/motion.dart';
import 'widgets/pickers.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.state,
    required this.conversationId,
  });

  final AppState state;
  final String conversationId;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final List<Attachment> _attachments = <Attachment>[];
  int _lastLength = 0;
  int _lastTextLength = 0;

  Color get _accent => accentColorOf(
    widget.state.settings.accent,
    dark: Theme.of(context).brightness == Brightness.dark,
  );

  Conversation? get _conv {
    for (final Conversation c in widget.state.conversations) {
      if (c.id == widget.conversationId) return c;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_onState);
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToBottom());
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onState() {
    final Conversation? conv = _conv;
    if (conv == null) return;
    final int total = conv.messages.fold<int>(
      0,
      (int sum, ChatMessage m) => sum + m.text.length,
    );
    if (conv.messages.length != _lastLength || total != _lastTextLength) {
      _lastLength = conv.messages.length;
      _lastTextLength = total;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
  }

  void _jumpToBottom() {
    if (!_scroll.hasClients) return;
    _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  void _scrollToBottom() {
    if (!_scroll.hasClients) return;
    final double distance =
        _scroll.position.maxScrollExtent - _scroll.position.pixels;
    if (distance > 600) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent + 120,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: widget.state.settings.imageQuality,
    );
    if (file == null) return;
    final String path = await widget.state.importImage(File(file.path));
    if (!mounted) return;
    setState(() {
      _attachments.add(Attachment(path: path, name: file.name, isImage: true));
    });
  }

  void _send() {
    final String text = _controller.text;
    final List<Attachment> attachments = List<Attachment>.of(_attachments);
    _controller.clear();
    setState(_attachments.clear);
    widget.state.send(text, attachments: attachments);
  }

  void _openStep(ToolStep step) {
    String? content;
    for (final File f in widget.state.workspaceFiles) {
      if (f.path.endsWith(step.target)) {
        try {
          content = f.readAsStringSync();
        } catch (_) {}
        break;
      }
    }
    showStepDetail(context, step: step, content: content, accent: _accent);
  }

  Future<void> _saveCode(String code, String language) async {
    final String ext = language.isEmpty ? 'txt' : language.toLowerCase();
    final String name = 'snippet-${DateTime.now().millisecondsSinceEpoch}.$ext';
    await widget.state.addWorkspaceText(name, code);
    if (!mounted) return;
    final L10n l = L10nScope.of(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l.savedToWorkspace)));
  }

  Future<void> _showMenu(Conversation conv) async {
    final L10n l = L10nScope.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        final ColorScheme scheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: GlassContainer(
              shape: const LiquidRoundedSuperellipse(borderRadius: 26),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ListTile(
                    leading: Icon(Icons.tune_rounded, color: scheme.onSurface),
                    title: Text(
                      l.systemPrompt,
                      style: appText(color: scheme.onSurface),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      openPromptSheet(context, widget.state, conv);
                    },
                  ),
                  ListTile(
                    leading: Icon(
                      Icons.drive_file_rename_outline_rounded,
                      color: scheme.onSurface,
                    ),
                    title: Text(
                      l.rename,
                      style: appText(color: scheme.onSurface),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _renameDialog(conv);
                    },
                  ),
                  ListTile(
                    leading: Icon(
                      Icons.cleaning_services_rounded,
                      color: scheme.onSurface,
                    ),
                    title: Text(
                      l.clearChat,
                      style: appText(color: scheme.onSurface),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      widget.state.clearChat(conv);
                    },
                  ),
                  ListTile(
                    leading: Icon(
                      Icons.delete_outline_rounded,
                      color: scheme.error,
                    ),
                    title: Text(
                      l.deleteChat,
                      style: appText(color: scheme.error),
                    ),
                    onTap: () async {
                      Navigator.of(sheetContext).pop();
                      final bool? ok = await GlassDialog.show<bool>(
                        context: context,
                        title: l.deleteChat,
                        message: l.confirmDeleteChat,
                        actions: <GlassDialogAction>[
                          GlassDialogAction(
                            label: l.cancel,
                            onPressed: () => Navigator.of(context).pop(false),
                          ),
                          GlassDialogAction(
                            label: l.delete,
                            isDestructive: true,
                            onPressed: () => Navigator.of(context).pop(true),
                          ),
                        ],
                      );
                      if (ok == true) {
                        await widget.state.deleteConversation(conv.id);
                        if (mounted) Navigator.of(context).pop();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _renameDialog(Conversation conv) async {
    final TextEditingController controller = TextEditingController(
      text: conv.title,
    );
    final L10n l = L10nScope.of(context);
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(l.rename),
          content: TextField(controller: controller, autofocus: true),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () {
                conv.title = controller.text.trim();
                widget.state.saveConversation(conv);
                Navigator.of(dialogContext).pop();
              },
              child: Text(l.save),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: widget.state,
      builder: (BuildContext context, Widget? child) {
        final Conversation? conv = _conv;
        if (conv == null) {
          return AppScaffold(
            body: Center(
              child: Text(
                l.noChatsTitle,
                style: appText(color: scheme.onSurface),
              ),
            ),
          );
        }
        final List<ChatMessage> messages = conv.messages;
        return AppScaffold(
          title: Text(
            conv.title.isEmpty ? l.newChat : conv.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          leading: AppIconButton(
            icon: Directionality.of(context) == TextDirection.rtl
                ? Icons.arrow_forward_rounded
                : Icons.arrow_back_rounded,
            onPressed: () => Navigator.of(context).maybePop(),
            semanticLabel: l.done,
          ),
          actions: <Widget>[
            AppIconButton(
              icon: Icons.more_horiz_rounded,
              onPressed: () => _showMenu(conv),
              semanticLabel: l.chatDetails,
            ),
          ],
          body: Column(
            children: <Widget>[
              Expanded(
                child: messages.isEmpty
                    ? _EmptyChat(accent: _accent, text: l.newChatHint)
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(18, 92, 18, 16),
                        itemCount: messages.length,
                        itemBuilder: (BuildContext context, int index) {
                          final ChatMessage message = messages[index];
                          return MessageTile(
                            message: message,
                            accent: _accent,
                            onRetry: () => widget.state.retryLast(conv),
                            onSaveCode: _saveCode,
                            onOpenStep: _openStep,
                          );
                        },
                      ),
              ),
              Composer(
                controller: _controller,
                accent: _accent,
                modelName: conv.model.isEmpty
                    ? widget.state.activeProvider.model
                    : conv.model,
                onSend: _send,
                onStop: widget.state.stopStreaming,
                onAttach: _pickImage,
                onPickModel: () =>
                    openModelPicker(context, widget.state, conversation: conv),
                attachments: _attachments,
                onRemoveAttachment: (Attachment a) =>
                    setState(() => _attachments.remove(a)),
                streaming: widget.state.streaming,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.accent, required this.text});

  final Color accent;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppMark(size: 58, accent: accent),
          const SizedBox(height: 16),
          Text(
            text,
            style: appText(
              size: 14,
              color: scheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

class MessageTile extends StatelessWidget {
  const MessageTile({
    super.key,
    required this.message,
    required this.accent,
    required this.onRetry,
    required this.onSaveCode,
    this.onOpenStep,
  });

  final ChatMessage message;
  final Color accent;
  final VoidCallback onRetry;
  final void Function(String code, String language) onSaveCode;
  final void Function(ToolStep step)? onOpenStep;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final L10n l = L10nScope.of(context);
    final bool isUser = message.role == Role.user;

    if (isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 26, left: 44),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            if (message.attachments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: message.attachments.map((Attachment a) {
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 96,
                        height: 96,
                        child: a.isImage && File(a.path).existsSync()
                            ? Image.file(File(a.path), fit: BoxFit.cover)
                            : Container(
                                color: scheme.onSurface.withValues(alpha: 0.06),
                                child: Icon(
                                  Icons.insert_drive_file_outlined,
                                  color: scheme.onSurface,
                                ),
                              ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            if (message.text.trim().isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.18),
                  borderRadius: const BorderRadiusDirectional.only(
                    topStart: Radius.circular(20),
                    topEnd: Radius.circular(20),
                    bottomStart: Radius.circular(20),
                    bottomEnd: Radius.circular(6),
                  ),
                  border: Border.all(color: accent.withValues(alpha: 0.25)),
                ),
                child: Text(
                  message.text,
                  style: appText(
                    size: 15,
                    color: scheme.onSurface,
                    height: 1.55,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 28, right: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 3, right: 12),
            child: AppMark(size: 28, accent: accent),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (message.steps.isNotEmpty)
                  StepGroup(
                    steps: message.steps,
                    accent: accent,
                    onOpenStep: onOpenStep,
                  ),
                if (message.text.isEmpty && message.streaming)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: StreamingDots(color: accent),
                  )
                else
                  MarkdownView(
                    text: message.text,
                    baseStyle: appText(
                      size: 15,
                      color: scheme.onSurface,
                      height: 1.62,
                    ),
                    accent: accent,
                    onSaveCode: onSaveCode,
                  ),
                if (message.streaming && message.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        BlinkingCursor(color: accent),
                        const SizedBox(width: 8),
                        Text(
                          l.thinking,
                          style: appText(
                            size: 11,
                            color: scheme.onSurface.withValues(alpha: 0.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (message.error != null)
                  ErrorNote(message: message.error!, onRetry: onRetry),
                if (!message.streaming && message.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: <Widget>[
                        _MessageAction(
                          icon: Icons.content_copy_rounded,
                          label: l.copy,
                          color: scheme.onSurface.withValues(alpha: 0.4),
                          onTap: () => Clipboard.setData(
                            ClipboardData(text: message.text),
                          ),
                        ),
                      ],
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

class _MessageAction extends StatelessWidget {
  const _MessageAction({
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
            Text(label, style: appText(size: 11.5, color: color)),
          ],
        ),
      ),
    );
  }
}
