import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'widgets/app_shell.dart';
import 'widgets/common.dart';
import 'widgets/composer.dart';
import 'widgets/markdown_view.dart';
import 'widgets/steps.dart';
import 'widgets/lumen_avatar.dart';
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
  bool _search = false;
  bool _think = false;
  final SpeechToText _speech = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _listening = false;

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

  Future<void> _dictate() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    if (!await _speech.initialize()) return;
    if (!mounted) return;
    setState(() => _listening = true);
    await _speech.listen(
      localeId: 'ar_EG',
      onResult: (SpeechRecognitionResult result) {
        if (!mounted) return;
        _controller.text = result.recognizedWords;
        _controller.selection = TextSelection.collapsed(
          offset: _controller.text.length,
        );
      },
    );
  }

  Future<void> _speak(String text) async {
    await _tts.stop();
    await _tts.setLanguage('ar');
    await _tts.speak(text);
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

  Future<void> _pickVideo() async {
    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return;
    final String path = await widget.state.importImage(File(file.path));
    if (!mounted) return;
    setState(() {
      _attachments.add(Attachment(path: path, name: file.name, isImage: false));
    });
  }

  Future<void> _pickFile() async {
    final List<PlatformFile> picked = await FilePicker.pickFiles();
    final String? source = picked.isEmpty ? null : picked.first.path;
    if (source == null) return;
    final String path = await widget.state.importImage(File(source));
    if (!mounted) return;
    setState(() {
      _attachments.add(
        Attachment(
          path: path,
          name: source.split(Platform.pathSeparator).last,
          isImage: false,
        ),
      );
    });
  }

  /// The plus opens a sheet, not the gallery: photo, video, or any file.
  Future<void> _showAttachSheet() async {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final L10n l = L10nScope.of(context);
    final String? choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        Widget row(IconData icon, String label, String value) {
          return ListTile(
            leading: Icon(icon, color: scheme.onSurface, size: 22),
            title: Text(
              label,
              style: appText(size: 15, color: scheme.onSurface),
            ),
            onTap: () => Navigator.of(ctx).pop(value),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Material(
              type: MaterialType.transparency,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: scheme.onSurface.withValues(alpha: 0.08),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    row(Icons.image_outlined, l.attachImage, 'photo'),
                    row(Icons.videocam_outlined, 'فيديو', 'video'),
                    row(Icons.attach_file_rounded, l.attachFile, 'file'),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    if (!mounted || choice == null) return;
    if (choice == 'photo') await _pickImage();
    if (choice == 'video') await _pickVideo();
    if (choice == 'file') await _pickFile();
  }

  void _send() {
    final String text = _controller.text;
    final List<Attachment> attachments = List<Attachment>.of(_attachments);
    _controller.clear();
    setState(_attachments.clear);
    widget.state.send(
      text,
      attachments: attachments,
      webSearch: _search,
      think: _think,
    );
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
                    leading: Icon(
                      Icons.memory_rounded,
                      color: scheme.onSurface,
                    ),
                    title: Text(
                      conv.model.isEmpty
                          ? widget.state.activeProvider.model
                          : conv.model,
                      style: appText(color: scheme.onSurface),
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      openModelPicker(
                        context,
                        widget.state,
                        conversation: conv,
                      );
                    },
                  ),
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
            icon: Icons.add_comment_outlined,
            onPressed: () {
              HapticFeedback.selectionClick();
              final Conversation fresh = widget.state.createConversation();
              Navigator.of(context).pushReplacement(
                GlassPageRoute(
                  builder: (BuildContext context) =>
                      ChatPage(state: widget.state, conversationId: fresh.id),
                ),
              );
            },
            semanticLabel: l.newChat,
          ),
          actions: <Widget>[
            AppIconButton(
              icon: widget.state.settings.haptics
                  ? Icons.volume_up_outlined
                  : Icons.volume_off_outlined,
              onPressed: () {
                HapticFeedback.selectionClick();
                widget.state.updateSettings(
                  widget.state.settings.copyWith(
                    haptics: !widget.state.settings.haptics,
                  ),
                );
              },
              semanticLabel: l.muteLabel,
            ),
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
                        padding: const EdgeInsets.fromLTRB(20, 92, 20, 20),
                        itemCount: messages.length,
                        itemBuilder: (BuildContext context, int index) {
                          final ChatMessage message = messages[index];
                          final bool firstOfReply =
                              message.role == Role.assistant &&
                              (index == 0 ||
                                  messages[index - 1].role != Role.assistant);
                          return MessageAppear(
                            key: ValueKey<String>(message.id),
                            child: MessageTile(
                              message: message,
                              accent: _accent,
                              showAuthor: firstOfReply,
                              onRetry: () => widget.state.retryLast(conv),
                              onSaveCode: _saveCode,
                              onOpenStep: _openStep,
                              onSpeak: _speak,
                              onFeedback: (int? value) {
                                message.feedback = value;
                                HapticFeedback.selectionClick();
                                widget.state.bumpWorkspace();
                              },
                            ),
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
                onAttach: _showAttachSheet,
                onPickModel: () =>
                    openModelPicker(context, widget.state, conversation: conv),
                attachments: _attachments,
                onRemoveAttachment: (Attachment a) =>
                    setState(() => _attachments.remove(a)),
                streaming: widget.state.streaming,
                onVoice: _dictate,
                searchOn: _search,
                thinkOn: _think,
                onSearch: () => setState(() => _search = !_search),
                onThink: () => setState(() => _think = !_think),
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

/// One message. The assistant speaks full width with a small mark and its name
/// once per reply, the user gets a warm bubble, and the actions under a reply
/// are two quiet icons so they never take a line of their own.
class MessageTile extends StatelessWidget {
  const MessageTile({
    super.key,
    required this.message,
    required this.accent,
    required this.onRetry,
    required this.onSaveCode,
    required this.onFeedback,
    required this.onSpeak,
    this.onOpenStep,
    this.showAuthor = false,
  });

  final ChatMessage message;
  final Color accent;
  final VoidCallback onRetry;
  final void Function(String code, String language) onSaveCode;
  final void Function(int? value) onFeedback;
  final void Function(String text) onSpeak;
  final void Function(ToolStep step)? onOpenStep;
  final bool showAuthor;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool isUser = message.role == Role.user;

    if (isUser) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(bottom: 22, start: 52),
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
                  color: dark ? Palette.surfaceAlt : Palette.surfaceAltLight,
                  borderRadius: const BorderRadiusDirectional.only(
                    topStart: Radius.circular(24),
                    topEnd: Radius.circular(24),
                    bottomStart: Radius.circular(24),
                    bottomEnd: Radius.circular(9),
                  ),
                  border: Border.all(
                    color: dark
                        ? const Color(0x1AFFFFFF)
                        : const Color(0x12000000),
                  ),
                ),
                child: Text(
                  message.text,
                  style: appText(
                    size: 15,
                    color: scheme.onSurface,
                    height: 1.6,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (showAuthor)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: <Widget>[
                  LumenAvatar(
                    color: scheme.onSurface,
                    size: 20,
                    working: message.streaming,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Lumen',
                    style: appText(
                      size: 11,
                      weight: FontWeight.w600,
                      color: scheme.onSurface.withValues(alpha: 0.42),
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            ),
          if (message.steps.isNotEmpty)
            StepGroup(
              steps: message.steps,
              accent: accent,
              onOpenStep: onOpenStep,
            ),
          if (message.text.isEmpty && message.streaming)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ThinkingLine(
                started: message.createdAt,
                accent: accent,
              ),
            )
          else ...<Widget>[
            if (message.doneAt != null && message.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ThinkingLine(
                  started: message.createdAt,
                  done: message.doneAt,
                  accent: accent,
                ),
              ),
            MarkdownView(
              text: message.text,
              baseStyle: appText(
                size: 15.5,
                color: scheme.onSurface,
                height: 1.72,
              ),
              accent: accent,
              onSaveCode: onSaveCode,
            ),
          ],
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
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: <Widget>[
                  _MiniIcon(
                    icon: Icons.content_copy_rounded,
                    label: l.copy,
                    color: scheme.onSurface.withValues(alpha: 0.38),
                    onTap: () => Clipboard.setData(
                      ClipboardData(text: message.text),
                    ),
                  ),
                  const SizedBox(width: 2),
                  _MiniIcon(
                    icon: Icons.bookmark_add_outlined,
                    label: l.saveToWorkspace,
                    color: scheme.onSurface.withValues(alpha: 0.38),
                    onTap: () => onSaveCode(message.text, 'md'),
                  ),
                  const SizedBox(width: 2),
                  _MiniIcon(
                    icon: Icons.refresh_rounded,
                    label: l.retryLabel,
                    color: scheme.onSurface.withValues(alpha: 0.38),
                    onTap: onRetry,
                  ),
                  const SizedBox(width: 2),
                  _MiniIcon(
                    icon: Icons.thumb_up_outlined,
                    label: l.thumbUpLabel,
                    active: message.feedback == 1,
                    color: scheme.onSurface.withValues(alpha: 0.38),
                    onTap: () => onFeedback(message.feedback == 1 ? null : 1),
                  ),
                  const SizedBox(width: 2),
                  _MiniIcon(
                    icon: Icons.thumb_down_outlined,
                    label: l.thumbDownLabel,
                    active: message.feedback == -1,
                    color: scheme.onSurface.withValues(alpha: 0.38),
                    onTap: () => onFeedback(message.feedback == -1 ? null : -1),
                  ),
                  const SizedBox(width: 2),
                  _MiniIcon(
                    icon: Icons.volume_up_outlined,
                    label: l.speakLabel,
                    color: scheme.onSurface.withValues(alpha: 0.38),
                    onTap: () => onSpeak(message.text),
                  ),
                  const SizedBox(width: 2),
                  _MiniIcon(
                    icon: Icons.ios_share_rounded,
                    label: l.shareLabel,
                    color: scheme.onSurface.withValues(alpha: 0.38),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: message.text));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l.copied)),
                      );
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniIcon extends StatelessWidget {
  const _MiniIcon({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            icon,
            size: 15,
            color: active ? Theme.of(context).colorScheme.primary : color,
          ),
        ),
      ),
    );
  }
}
