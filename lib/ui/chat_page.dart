import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:share_plus/share_plus.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/voice.dart';
import '../data/voice_notes.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'widgets/forward_sheet.dart';
import 'widgets/app_shell.dart';
import 'widgets/common.dart';
import 'workspace_page.dart';
import 'settings/models_page.dart';
import '../data/web_agent.dart';
import 'widgets/agent_card.dart';
import 'widgets/home_composer.dart';
import 'widgets/add_to_chat_sheet.dart';
import 'widgets/voice_note_sheet.dart';
import 'widgets/model_sheet.dart';
import 'widgets/markdown_view.dart';
import 'widgets/steps.dart';
import 'widgets/lumen_avatar.dart';
import 'widgets/motion.dart';
import 'widgets/lumen_motion.dart';
import 'widgets/pickers.dart';
import 'search_page.dart';
import 'package:url_launcher/url_launcher.dart';

/// Copying says so. A copy that changes nothing on screen is the same as a tap
/// that did not land, so every copy in the chat goes through here.
void copyWords(ScaffoldMessengerState messenger, L10n l, String text) {
  if (text.trim().isEmpty) return;
  HapticFeedback.selectionClick();
  Clipboard.setData(ClipboardData(text: text));
  messenger.showSnackBar(SnackBar(content: Text(l.copied)));
}

/// The share icon opens the phone's own share sheet, so a reply can go to
/// WhatsApp or anywhere else. If the sheet cannot open, the words are copied
/// and the app says so rather than doing nothing.
Future<void> shareWords(BuildContext context, L10n l, String text) async {
  if (text.trim().isEmpty) return;
  HapticFeedback.selectionClick();
  try {
    await SharePlus.instance.share(ShareParams(text: text, subject: 'Lumen'));
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l.copied)));
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({
    super.key,
    required this.state,
    required this.conversationId,
    this.highlight,
    this.onExit,
    this.initialAttachments = const <Attachment>[],
  });

  final AppState state;
  final String conversationId;

  /// Set when the page is hosted inside the home screen after the first
  /// message, so the bar can offer a way back to the greeting.
  final VoidCallback? onExit;

  /// Text to mark inside the conversation, set when the chat was opened from
  /// the search page so the match is visible without hunting for it.
  final String? highlight;

  /// Pictures that arrived from another app's share sheet, already waiting in
  /// the field so he only has to say what he wants done with them.
  final List<Attachment> initialAttachments;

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

  /// 0 quick, 1 balanced, 2 deep. It moves the token budget and, at deep, turns
  /// the thinking step on. Kept in settings so it survives a restart.
  int get _effort {
    final int tokens = widget.state.settings.maxTokens;
    if (tokens <= 1024) return 0;
    if (tokens <= 2560) return 1;
    return 2;
  }

  void _cycleEffort() {
    final int next = (_effort + 1) % 3;
    setState(() => _think = next == 2);
    final int tokens = next == 0 ? 800 : (next == 1 ? 2048 : 4096);
    widget.state.updateSettings(
      widget.state.settings.copyWith(maxTokens: tokens),
    );
  }

  final SpeechToText _speech = SpeechToText();
  final TextEditingController _find = TextEditingController();
  final FocusNode _chatFocus = FocusNode();
  final Map<String, GlobalKey> _msgKeys = <String, GlobalKey>{};
  bool _findOpen = false;
  int _matchIndex = 0;
  bool _listening = false;
  bool _wasStreaming = false;

  /// True while the live page sits in the captcha dialog instead of the card.
  bool _pageInDialog = false;

  /// The message being rewritten, when the composer is in edit mode.
  String? _editingId;

  /// Messages picked for a bulk copy, forward or delete.
  final Set<String> _selected = <String>{};

  bool get _selecting => _selected.isNotEmpty;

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
    _attachments.addAll(widget.initialAttachments);
    widget.state.addListener(_onState);
    // Pick up whatever he had typed here and left unsent.
    final Conversation? existing = _conv;
    if (existing != null && existing.draft.isNotEmpty) {
      _controller.text = existing.draft;
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
    }
    _controller.addListener(_saveDraft);
    // When he has the "ask before each command" switch on, the terminal tool
    // waits here for his answer instead of running on its own.
    widget.state.askTerminalApproval = _askTerminalApproval;
    widget.state.askHumanPage = _askHumanPage;
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpToBottom());
  }

  /// Autosaves the unsent text with the conversation, so the drawer can show
  /// a draft line and coming back finds the words in place.
  void _saveDraft() {
    final Conversation? conv = _conv;
    if (conv == null) return;
    if (conv.draft == _controller.text) return;
    widget.state.setDraft(conv, _controller.text);
  }

  @override
  void dispose() {
    widget.state.removeListener(_onState);
    _controller.removeListener(_saveDraft);
    _find.dispose();
    _chatFocus.dispose();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onState() {
    final Conversation? conv = _conv;
    if (conv == null) return;
    // The moment a reply finishes, read it out if he asked for that.
    if (_wasStreaming && !widget.state.streaming) {
      _wasStreaming = false;
      if (widget.state.settings.speakReplies && conv.messages.isNotEmpty) {
        final ChatMessage last = conv.messages.last;
        if (last.role == Role.assistant && last.error == null) {
          _speak(last.text);
        }
      }
    } else if (widget.state.streaming) {
      _wasStreaming = true;
    }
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

  /// Speaking is the device's own Arabic voice, at a slower rate than its
  /// default, and it prefers an ar-EG voice when the phone has one.
  Future<void> _speak(String text) async {
    await Voice.instance.speak(text);
  }

  /// Records a voice note and puts it in this message's attachments.
  Future<void> _recordVoiceNote() async {
    final String? path = await VoiceNoteSheet.show(context);
    if (path == null || !mounted) return;
    final String name = path.split('/').last;
    setState(() {
      _attachments.add(Attachment(path: path, name: name, isImage: false));
    });
  }

  /// The + in the chat's field: the same sheet as home, wired to the same
  /// real pickers and to this chat's web-search switch.
  Future<void> _showAddSheet() async {
    HapticFeedback.selectionClick();
    final Conversation? conv = _conv;
    await AddToChatSheet.show(
      context,
      webSearch: _search,
      onWebSearch: (bool v) => setState(() => _search = v),
      onFiles: _pickFile,
      onPhotos: _pickImage,
      onCamera: _pickCamera,
      onVoice: _recordVoiceNote,
      onProject: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => WorkspacePage(state: widget.state),
        ),
      ),
      onConnectors: () => Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => ModelsPage(state: widget.state),
        ),
      ),
      projectName: conv == null ? '' : conv.title,
    );
  }

  Future<void> _pickCamera() async {
    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: widget.state.settings.imageQuality,
    );
    if (file == null) return;
    final String path = await widget.state.importImage(File(file.path));
    if (!mounted) return;
    setState(() {
      _attachments.add(Attachment(path: path, name: file.name, isImage: true));
    });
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
  void _send() {
    HapticFeedback.selectionClick();
    final String text = _controller.text;
    final List<Attachment> attachments = List<Attachment>.of(_attachments);
    final String? editing = _editingId;
    _controller.clear();
    setState(() {
      _attachments.clear();
      _editingId = null;
    });
    final Conversation? conv = _conv;
    if (editing != null && conv != null) {
      // Sending from edit mode rewrites that message and answers again.
      widget.state.editAndResend(
        conv,
        editing,
        text,
        webSearch: _search,
        think: _think,
      );
      return;
    }
    widget.state.send(
      text,
      attachments: attachments,
      webSearch: _search,
      think: _think,
    );
  }

  void _openStep(ToolStep step) {
    String? content;
    // A step with no file of its own (a reminder, a voice note) must not be
    // matched against the workspace: an empty target used to end the path
    // check on the first file and show an unrelated file's source, which read
    // as an error with someone else's code inside it.
    final String target = step.target.trim();
    if (target.length > 1) {
      for (final File f in widget.state.workspaceFiles) {
        if (f.path.endsWith(target)) {
          try {
            content = f.readAsStringSync();
          } catch (_) {}
          break;
        }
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: <Widget>[
            const LumenMotion(
              'success',
              color: Color(0xFFFFBB9E),
              width: 26,
              height: 26,
              zoom: 1.24,
              fallback: Icon(
                Icons.check_rounded,
                color: Color(0xFFFFBB9E),
                size: 17,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(l.savedToWorkspace)),
          ],
        ),
      ),
    );
  }

  Future<void> _showMenu(Conversation conv) async {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color card = dark ? Palette.surface : Palette.surfaceLight;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = _accent;
    final Color danger = Theme.of(context).colorScheme.error;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    final bool rtl = Directionality.of(context) == TextDirection.rtl;

    Widget row({
      required IconData icon,
      required String label,
      required VoidCallback tap,
      String? sub,
      bool red = false,
      bool tick = false,
    }) {
      final Color tint = red ? danger : accent;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: card,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              tap();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tint.withValues(alpha: 0.12),
                    ),
                    child: Icon(icon, size: 19, color: tint),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appText(
                            size: 15,
                            weight: FontWeight.w600,
                            color: red ? danger : ink,
                          ),
                        ),
                        if (sub != null && sub.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: appText(size: 12.5, color: dim),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    tick
                        ? Icons.check_rounded
                        : (rtl
                              ? Icons.chevron_right_rounded
                              : Icons.chevron_left_rounded),
                    size: 20,
                    color: tick ? accent : dim,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (BuildContext sheetContext) {
        void run(VoidCallback action) {
          Navigator.of(sheetContext).pop();
          action();
        }

        return Material(
          type: MaterialType.transparency,
          child: DefaultTextStyle(
            style: appText(size: 15, color: ink),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxHeight),
              child: Container(
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF171614)
                      : const Color(0xFFF7F6F2),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Center(
                          child: Container(
                            width: 38,
                            height: 4,
                            decoration: BoxDecoration(
                              color: dim.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                l.chatDetails,
                                style: appSerif(size: 19, color: ink),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => Navigator.of(sheetContext).pop(),
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: dim.withValues(alpha: 0.12),
                                ),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        row(
                          icon: Icons.memory_rounded,
                          label: conv.model.isEmpty
                              ? widget.state.activeProvider.model
                              : conv.model,
                          sub: widget.state
                              .providerById(
                                conv.providerId.isEmpty
                                    ? widget.state.settings.providerId
                                    : conv.providerId,
                              )
                              ?.name,
                          tap: () => run(
                            () => ModelSheet.show(
                              context,
                              widget.state,
                              conversation: conv,
                            ),
                          ),
                        ),
                        row(
                          icon: Icons.tune_rounded,
                          label: l.systemPrompt,
                          tap: () => run(
                            () => openPromptSheet(context, widget.state, conv),
                          ),
                        ),
                        row(
                          icon: Icons.drive_file_rename_outline_rounded,
                          label: l.rename,
                          tap: () => run(() => _renameDialog(conv)),
                        ),
                        row(
                          icon: Icons.ios_share_rounded,
                          label: l.exportChat,
                          tap: () => run(() => _exportChat(conv)),
                        ),
                        row(
                          icon: Icons.text_increase_rounded,
                          label: l.textLarge,
                          tap: () => run(() {
                            final double next =
                                (widget.state.settings.fontScale + 0.1).clamp(
                                  0.85,
                                  1.35,
                                );
                            widget.state.updateSettings(
                              widget.state.settings.copyWith(fontScale: next),
                            );
                          }),
                        ),
                        row(
                          icon: Icons.text_decrease_rounded,
                          label: l.textSmall,
                          tap: () => run(() {
                            final double next =
                                (widget.state.settings.fontScale - 0.1).clamp(
                                  0.85,
                                  1.35,
                                );
                            widget.state.updateSettings(
                              widget.state.settings.copyWith(fontScale: next),
                            );
                          }),
                        ),
                        row(
                          icon: _think
                              ? Icons.lightbulb_rounded
                              : Icons.lightbulb_outline_rounded,
                          label: l.thinkLabel,
                          tick: _think,
                          tap: () =>
                              run(() => setState(() => _think = !_think)),
                        ),
                        row(
                          icon: Icons.search_rounded,
                          label: l.findInChat,
                          tap: () =>
                              run(() => setState(() => _findOpen = true)),
                        ),
                        row(
                          icon: conv.archived
                              ? Icons.unarchive_outlined
                              : Icons.archive_outlined,
                          label: conv.archived
                              ? l.unarchiveChat
                              : l.archiveChat,
                          tap: () =>
                              run(() => widget.state.toggleArchive(conv)),
                        ),
                        row(
                          icon: Icons.cleaning_services_rounded,
                          label: l.clearChat,
                          red: true,
                          tap: () => run(() => widget.state.clearChat(conv)),
                        ),
                        row(
                          icon: Icons.delete_outline_rounded,
                          label: l.deleteChat,
                          red: true,
                          tap: () => run(() async {
                            final bool? yes = await _confirmDelete();
                            if (yes == true) {
                              await widget.state.deleteConversation(conv.id);
                              if (mounted) Navigator.of(context).maybePop();
                            }
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<bool?> _confirmDelete() {
    final L10n l = L10nScope.of(context);
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(l.deleteChat),
        content: Text(l.confirmDeleteChat),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<ChatMessage> _matches(Conversation conv) {
    final String q = _find.text.trim().toLowerCase();
    if (q.isEmpty) return <ChatMessage>[];
    return conv.messages
        .where((ChatMessage m) => m.text.toLowerCase().contains(q))
        .toList();
  }

  void _jumpTo(int index, Conversation conv) {
    final List<ChatMessage> hits = _matches(conv);
    if (hits.isEmpty) return;
    final int wrapped = ((index % hits.length) + hits.length) % hits.length;
    setState(() => _matchIndex = wrapped);
    final BuildContext? target = _msgKeys[hits[wrapped].id]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignment: 0.2,
      );
    }
  }

  /// Long-press on any message: the actions that make sense for it, without
  /// leaving the conversation.
  Future<void> _messageSheet(Conversation conv, ChatMessage message) async {
    final L10n l = L10nScope.of(context);
    final bool mine = message.role == Role.user;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        final ColorScheme scheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Material(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(26),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    ListTile(
                      leading: Icon(
                        Icons.content_copy_rounded,
                        color: scheme.onSurface,
                      ),
                      title: Text(
                        l.copy,
                        style: appText(color: scheme.onSurface),
                      ),
                      onTap: () {
                        final ScaffoldMessengerState m = ScaffoldMessenger.of(
                          sheetContext,
                        );
                        Navigator.of(sheetContext).pop();
                        copyWords(m, l, message.text);
                      },
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.ios_share_rounded,
                        color: scheme.onSurface,
                      ),
                      title: Text(
                        l.shareLabel,
                        style: appText(color: scheme.onSurface),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        shareWords(sheetContext, l, message.text);
                      },
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.format_quote_rounded,
                        color: scheme.onSurface,
                      ),
                      title: Text(
                        l.copyQuote,
                        style: appText(color: scheme.onSurface),
                      ),
                      onTap: () {
                        final ScaffoldMessengerState m = ScaffoldMessenger.of(
                          sheetContext,
                        );
                        Navigator.of(sheetContext).pop();
                        final String quoted = message.text
                            .trim()
                            .split('\n')
                            .map((String line) => '> $line')
                            .join('\n');
                        copyWords(m, l, quoted);
                      },
                    ),
                    if (mine)
                      ListTile(
                        leading: Icon(
                          Icons.edit_outlined,
                          color: scheme.onSurface,
                        ),
                        title: Text(
                          l.editResend,
                          style: appText(color: scheme.onSurface),
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          setState(() {
                            _editingId = message.id;
                            _controller.text = message.text;
                            _controller.selection = TextSelection.collapsed(
                              offset: _controller.text.length,
                            );
                          });
                          _chatFocus.requestFocus();
                        },
                      ),
                    ListTile(
                      leading: Icon(
                        Icons.forward_rounded,
                        color: scheme.onSurface,
                      ),
                      title: Text(
                        l.forwardMessage,
                        style: appText(color: scheme.onSurface),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _forwardSheet(<ChatMessage>[message]);
                      },
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.checklist_rounded,
                        color: scheme.onSurface,
                      ),
                      title: Text(
                        l.selectMessages,
                        style: appText(color: scheme.onSurface),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        setState(() {
                          _selected
                            ..clear()
                            ..add(message.id);
                        });
                      },
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.bookmark_add_outlined,
                        color: scheme.onSurface,
                      ),
                      title: Text(
                        l.saveToWorkspace,
                        style: appText(color: scheme.onSurface),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _saveCode(message.text, 'md');
                      },
                    ),
                    if (!mine)
                      ListTile(
                        leading: Icon(
                          Icons.volume_up_outlined,
                          color: scheme.onSurface,
                        ),
                        title: Text(
                          l.speakLabel,
                          style: appText(color: scheme.onSurface),
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _speak(message.text);
                        },
                      ),
                    if (!mine)
                      ListTile(
                        leading: Icon(
                          Icons.refresh_rounded,
                          color: scheme.onSurface,
                        ),
                        title: Text(
                          l.retryLabel,
                          style: appText(color: scheme.onSurface),
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          widget.state.retryLast(conv);
                        },
                      ),
                    ListTile(
                      leading: Icon(
                        message.starred
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: scheme.onSurface,
                      ),
                      title: Text(
                        message.starred ? l.unstarMessage : l.starMessage,
                        style: appText(color: scheme.onSurface),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        widget.state.toggleStar(conv, message.id);
                      },
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.delete_outline_rounded,
                        color: scheme.error,
                      ),
                      title: Text(
                        l.deleteMessage,
                        style: appText(color: scheme.error),
                      ),
                      onTap: () async {
                        Navigator.of(sheetContext).pop();
                        final bool? yes = await showDialog<bool>(
                          context: context,
                          builder: (BuildContext dialogContext) {
                            final L10n dl = L10nScope.of(dialogContext);
                            return AlertDialog(
                              content: Text(dl.deleteMessageAsk),
                              actions: <Widget>[
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(false),
                                  child: Text(dl.cancel),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      Navigator.of(dialogContext).pop(true),
                                  child: Text(dl.delete),
                                ),
                              ],
                            );
                          },
                        );
                        if (yes != true) return;
                        widget.state.deleteMessage(conv, message.id);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Picks where a forwarded message should land, in the same sheet language
  /// as the "+" sheet rather than a dialog.
  Future<void> _forwardSheet(List<ChatMessage> messages) async {
    final L10n l = L10nScope.of(context);
    final List<Conversation> others = widget.state.conversations
        .where((Conversation c) => c.id != widget.conversationId && !c.archived)
        .toList();
    await ForwardSheet.show(
      context,
      chats: others,
      onNewChat: () {
        final Conversation fresh = widget.state.createConversation(open: false);
        for (final ChatMessage m in messages) {
          widget.state.forwardMessage(fresh, m);
        }
        _forwarded(l, fresh);
      },
      onPick: (Conversation target) {
        for (final ChatMessage m in messages) {
          widget.state.forwardMessage(target, m);
        }
        _forwarded(l, target);
      },
    );
  }

  List<ChatMessage> get _selectedMessages {
    final Conversation? conv = _conv;
    if (conv == null) return <ChatMessage>[];
    return conv.messages
        .where((ChatMessage m) => _selected.contains(m.id))
        .toList();
  }

  void _copySelected() {
    final List<ChatMessage> picked = _selectedMessages;
    if (picked.isEmpty) return;
    final String text = picked
        .map((ChatMessage m) => m.text.trim())
        .where((String t) => t.isNotEmpty)
        .join('\n\n');
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.selectionClick();
    setState(_selected.clear);
  }

  Future<void> _forwardSelected() async {
    final List<ChatMessage> picked = _selectedMessages;
    if (picked.isEmpty) return;
    setState(_selected.clear);
    await _forwardSheet(picked);
  }

  Future<void> _deleteSelected() async {
    final Conversation? conv = _conv;
    if (conv == null) return;
    final Set<String> ids = Set<String>.of(_selected);
    setState(_selected.clear);
    await widget.state.deleteMessages(conv, ids);
  }

  void _forwarded(L10n l, Conversation target) {
    HapticFeedback.selectionClick();
    final String title = target.title.isEmpty ? l.newChat : target.title;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('${l.forwardedTo} $title')));
  }

  /// A picture he sent opens full screen over the conversation, pinch to zoom.
  Future<void> _openAttachment(Attachment a) async {
    if (!a.isImage || !File(a.path).existsSync()) return;
    HapticFeedback.selectionClick();
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: const Color(0xEB0E0E0D),
        transitionDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        pageBuilder: (BuildContext context, _, _) =>
            _ImageViewer(path: a.path, name: a.name),
      ),
    );
  }

  /// Writes the conversation into the app's own workspace as a Markdown file,
  /// so it can be read outside Lumen and shared like any other document.
  Future<void> _exportChat(Conversation conv) async {
    final L10n l = L10nScope.of(context);
    final String title = conv.title.isEmpty ? 'Lumen' : conv.title;
    final StringBuffer out = StringBuffer();
    out.writeln('# $title');
    out.writeln();
    for (final ChatMessage m in conv.messages) {
      out.writeln(m.role == Role.user ? '## أنا' : '## Lumen');
      out.writeln();
      out.writeln(m.text.trim());
      out.writeln();
    }
    final String stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(RegExp(r'[:.]'), '-')
        .substring(0, 16);
    await widget.state.addWorkspaceText('chat-$stamp.md', out.toString());
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l.exportDone)));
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

  /// The run pauses here: the live page goes in front of him so he can clear a
  /// captcha or type a code, and the agent picks up the same page afterwards
  /// instead of starting over.
  Future<void> _askHumanPage(String site, String reason) async {
    if (!mounted) return;
    // The page can only be in one widget at a time, so the small card lets go
    // of it while the dialog holds it.
    setState(() => _pageInDialog = true);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    try {
      await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext _) => AgentHumanDialog(
          site: site,
          reason: reason,
          controller: WebAgent.instance.controller,
          onResume: () async {},
        ),
      );
    } finally {
      if (mounted) setState(() => _pageInDialog = false);
    }
  }

  /// One command, one yes or no. The command is shown exactly as it will run,
  /// in the same mono face the step detail uses, so nothing is hidden behind a
  /// summary.
  Future<bool> _askTerminalApproval(String command) async {
    if (!mounted) return false;
    final L10n l = L10nScope.of(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        final bool dark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: dark ? Palette.surface : Palette.surfaceLight,
          title: Text(
            l.terminalAskTitle,
            style: appText(
              size: 16,
              weight: FontWeight.w700,
              color: dark ? Palette.text : Palette.textLight,
            ),
          ),
          content: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dark ? Palette.surfaceAlt : const Color(0xFFF3EFE9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SelectableText(
                command,
                style: TextStyle(
                  fontFamily: 'JetBrainsMono',
                  fontSize: 12.5,
                  height: 1.5,
                  color: dark ? Palette.text : Palette.textLight,
                ),
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l.terminalAskRun),
            ),
          ],
        );
      },
    );
    return ok ?? false;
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
        final bool writing = messages.any((ChatMessage m) => m.streaming);
        return AppScaffold(
          // The bar floats over the conversation instead of pushing it down:
          // it carries the mark itself as a round button in the middle, with
          // round buttons either side, and nothing behind it but the chat.
          showTopBar: false,
          body: Stack(
            children: <Widget>[
              Column(
                children: <Widget>[
                  Expanded(
                    child: messages.isEmpty
                        ? _EmptyChat(accent: _accent, text: l.newChatHint)
                        : ListView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.fromLTRB(20, 92, 20, 18),
                            itemCount: messages.length,
                            itemBuilder: (BuildContext context, int index) {
                              final ChatMessage message = messages[index];
                              final bool firstOfReply =
                                  message.role == Role.assistant &&
                                  (index == 0 ||
                                      messages[index - 1].role !=
                                          Role.assistant);
                              final bool newDay =
                                  index == 0 ||
                                  !_sameDay(
                                    messages[index - 1].createdAt,
                                    message.createdAt,
                                  );
                              return MessageAppear(
                                key: ValueKey<String>(message.id),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: <Widget>[
                                    if (newDay)
                                      _DayLabel(
                                        at: message.createdAt,
                                        scheme: scheme,
                                      ),
                                    GestureDetector(
                                      key: _msgKeys.putIfAbsent(
                                        message.id,
                                        () => GlobalKey(),
                                      ),
                                      onLongPress: () {
                                        HapticFeedback.mediumImpact();
                                        _messageSheet(conv, message);
                                      },
                                      onTap: !_selecting
                                          ? null
                                          : () {
                                              HapticFeedback.selectionClick();
                                              setState(() {
                                                if (!_selected.add(
                                                  message.id,
                                                )) {
                                                  _selected.remove(message.id);
                                                }
                                              });
                                            },
                                      child: Container(
                                        foregroundDecoration:
                                            _selected.contains(message.id)
                                            ? BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(22),
                                                border: Border.all(
                                                  color: _accent,
                                                  width: 1.4,
                                                ),
                                              )
                                            : null,
                                        child: MessageTile(
                                          message: message,
                                          accent: _accent,
                                          showAuthor: firstOfReply,
                                          highlight:
                                              _findOpen &&
                                                  _find.text.trim().isNotEmpty
                                              ? _find.text.trim()
                                              : widget.highlight,
                                          onRetry: () =>
                                              widget.state.retryLast(conv),
                                          onSaveCode: _saveCode,
                                          onOpenStep: _openStep,
                                          onCancelReminder: (int id) async {
                                            await widget.state.runTool(
                                              'reminder_cancel',
                                              <String, dynamic>{'id': id},
                                            );
                                          },
                                          onOpenAttachment: _openAttachment,
                                          onSpeak: _speak,
                                          onContinue: () =>
                                              widget.state.continueLast(conv),
                                          onFeedback: (int? value) {
                                            message.feedback = value;
                                            HapticFeedback.selectionClick();
                                            widget.state.bumpWorkspace();
                                            // Written to disk so the rating is still there
                                            // the next time the app opens.
                                            widget.state.saveConversation(conv);
                                          },
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  // The same field as the home screen, down to the pixel: one
                  // card, the pale row, the input line, then plus, the model
                  // pill, the mic and the voice circle. Two different fields in
                  // one app was the mistake; there is one.
                  if (_selecting)
                    _SelectionBar(
                      count: L10nScope.of(
                        context,
                      ).selectedCount(_selected.length),
                      accent: _accent,
                      copyLabel: L10nScope.of(context).copySelected,
                      forwardLabel: L10nScope.of(context).forwardSelected,
                      deleteLabel: L10nScope.of(context).deleteSelected,
                      closeLabel: L10nScope.of(context).closeSelection,
                      onCopy: _copySelected,
                      onForward: _forwardSelected,
                      onDelete: _deleteSelected,
                      onClose: () => setState(_selected.clear),
                    ),
                  if (_editingId != null)
                    _EditBanner(
                      label: L10nScope.of(context).editingMessage,
                      cancelLabel: L10nScope.of(context).cancelEdit,
                      accent: _accent,
                      onCancel: () {
                        setState(() {
                          _editingId = null;
                          _controller.clear();
                        });
                      },
                    ),
                  if (!widget.state.agentRunning)
                    ResumeTaskStrip(
                      conversationId: widget.conversationId,
                      onResume: (String text) {
                        _controller.text = text;
                        _send();
                      },
                    ),
                  if (widget.state.agentRunning)
                    AgentCard(
                      step: widget.state.agentStep,
                      paused: widget.state.agentPaused,
                      showPreview: !_pageInDialog,
                      onCancel: widget.state.stopAgent,
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    child: HomeComposer(
                      controller: _controller,
                      focusNode: _chatFocus,
                      modelName: conv.model.isEmpty
                          ? widget.state.activeProvider.model
                          : conv.model,
                      onSend: _send,
                      onStop: widget.state.stopStreaming,
                      onAttach: _showAddSheet,
                      onPickModel: () => ModelSheet.show(
                        context,
                        widget.state,
                        conversation: conv,
                      ),
                      attachments: _attachments,
                      onRemoveAttachment: (Attachment a) =>
                          setState(() => _attachments.remove(a)),
                      streaming: widget.state.streaming,
                      onVoice: () => _dictate(),
                      onDictate: () => _dictate(),
                      searchOn: _search,
                      onToggleSearch: () => setState(() => _search = !_search),
                      listening: _listening,
                      effort: _effort,
                      onCycleEffort: _cycleEffort,
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _ChatTopBar(
                  onBack: widget.onExit,
                  writing: writing,
                  accent: _accent,
                  onNewChat: () {
                    HapticFeedback.selectionClick();
                    final Conversation fresh = widget.state
                        .createConversation();
                    Navigator.of(context).pushReplacement(
                      GlassPageRoute(
                        builder: (BuildContext context) => ChatPage(
                          state: widget.state,
                          conversationId: fresh.id,
                        ),
                      ),
                    );
                  },
                  onSearch: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).push(
                      GlassPageRoute(
                        builder: (BuildContext context) =>
                            ChatSearchPage(state: widget.state),
                      ),
                    );
                  },
                  onAvatar: () {
                    HapticFeedback.selectionClick();
                    openModelPicker(context, widget.state, conversation: conv);
                  },
                  onMore: () => _showMenu(conv),
                ),
              ),
              if (_findOpen)
                Positioned(
                  top: 78,
                  left: 14,
                  right: 14,
                  child: _FindBar(
                    controller: _find,
                    accent: _accent,
                    count: _matches(conv).length,
                    index: _matchIndex,
                    onChanged: () => setState(() => _matchIndex = 0),
                    onPrev: () => _jumpTo(_matchIndex - 1, conv),
                    onNext: () => _jumpTo(_matchIndex + 1, conv),
                    onClose: () => setState(() {
                      _findOpen = false;
                      _find.clear();
                      _matchIndex = 0;
                    }),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The floating top bar: transparent, sitting over the conversation, with the
/// Lumen mark itself as a round button in the middle and round buttons either
/// side. The mark animates here whenever a reply is being written, so the app's
/// one motion is visible from the top of the screen as well as beside the reply.
class _ChatTopBar extends StatelessWidget {
  const _ChatTopBar({
    required this.writing,
    required this.accent,
    required this.onNewChat,
    required this.onSearch,
    required this.onAvatar,
    required this.onMore,
    this.onBack,
  });

  final bool writing;
  final Color accent;
  final VoidCallback onNewChat;
  final VoidCallback onSearch;
  final VoidCallback onAvatar;
  final VoidCallback onMore;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color bg = dark ? Palette.bg : Palette.bgLight;
    return SizedBox(
      height: 104,
      child: Stack(
        alignment: Alignment.topCenter,
        children: <Widget>[
          // A faint veil, not a fill: the chat stays visible under the bar but
          // the buttons keep their edges when text scrolls behind them.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    // Solid at the very top and clear by the bottom of the
                    // bar: content passes behind the bar but is never
                    // readable through it, which is what made a heading look
                    // like it was colliding with the buttons.
                    colors: <Color>[
                      bg,
                      bg,
                      bg.withValues(alpha: 0.86),
                      bg.withValues(alpha: 0.0),
                    ],
                    stops: const <double>[0.0, 0.42, 0.66, 1.0],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Row(
              children: <Widget>[
                if (onBack != null)
                  AppIconButton(
                    icon: Icons.arrow_forward_rounded,
                    onPressed: onBack!,
                    semanticLabel: l.cancel,
                  ),
                AppIconButton(
                  icon: Icons.add_comment_outlined,
                  onPressed: onNewChat,
                  semanticLabel: l.newChat,
                ),
                const Spacer(),
                AppIconButton(
                  icon: Icons.search_rounded,
                  onPressed: onSearch,
                  semanticLabel: l.searchChats,
                ),
                AppIconButton(
                  icon: Icons.more_horiz_rounded,
                  onPressed: onMore,
                  semanticLabel: l.chatDetails,
                ),
              ],
            ),
          ),
          Semantics(
            button: true,
            label: 'Lumen',
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: InkResponse(
                onTap: onAvatar,
                radius: 30,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fg.withValues(alpha: 0.06),
                    border: Border.all(color: fg.withValues(alpha: 0.07)),
                  ),
                  alignment: Alignment.center,
                  child: LumenAvatar(color: fg, size: 26, working: writing),
                ),
              ),
            ),
          ),
        ],
      ),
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
          LumenMotion(
            'empty_chat',
            color: HomeColors.of(Theme.of(context).brightness).signal,
            width: 50,
            height: 45,
            fallback: AppMark(size: 42, accent: accent),
          ),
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
    this.onOpenAttachment,
    this.onCancelReminder,
    this.onContinue,
    this.showAuthor = false,
    this.highlight,
  });

  final ChatMessage message;
  final Color accent;
  final VoidCallback onRetry;
  final void Function(String code, String language) onSaveCode;
  final void Function(int? value) onFeedback;
  final void Function(String text) onSpeak;
  final void Function(ToolStep step)? onOpenStep;
  final void Function(Attachment attachment)? onOpenAttachment;
  final void Function(int reminderId)? onCancelReminder;

  /// Picks up a reply the provider cut off at the length limit.
  final VoidCallback? onContinue;
  final bool showAuthor;

  /// When set and found in the text, the message carries a small accent bar so
  /// a search hit is obvious in the conversation it was opened into.
  final String? highlight;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final bool isUser = message.role == Role.user;
    final bool marked =
        highlight != null &&
        highlight!.trim().isNotEmpty &&
        message.text.toLowerCase().contains(highlight!.trim().toLowerCase());

    if (isUser) {
      final bool sendBeat =
          message.showSendMotion && !MediaQuery.disableAnimationsOf(context);
      Widget decorate(Widget child) =>
          sendBeat ? _SendBeat(message: message, child: child) : child;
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
                    if (VoiceNotes.isNote(a.name)) {
                      return VoiceNoteChip(path: a.path, accent: accent);
                    }
                    return ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 96,
                        height: 96,
                        child: a.isImage && File(a.path).existsSync()
                            ? GestureDetector(
                                onTap: onOpenAttachment == null
                                    ? null
                                    : () => onOpenAttachment!(a),
                                child: Image.file(
                                  File(a.path),
                                  fit: BoxFit.cover,
                                ),
                              )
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
            if (marked)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _MatchMark(accent: accent),
              ),
            if (message.text.trim().isNotEmpty)
              decorate(
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 17,
                    vertical: 13,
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
                      size: 15.2,
                      color: scheme.onSurface,
                      height: 1.68,
                    ).copyWith(letterSpacing: 0.1),
                  ),
                ),
              )
            else if (sendBeat && message.attachments.isNotEmpty)
              decorate(const SizedBox(width: 22, height: 16)),
          ],
        ),
      );
    }

    return Padding(
      // A little more air between turns: the reply reads as its own thought
      // instead of running into the one above it.
      padding: const EdgeInsets.only(bottom: 30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (marked) _MatchMark(accent: accent),
          if (showAuthor)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: <Widget>[
                  LumenAvatar(
                    color: scheme.onSurface,
                    size: 22,
                    working: message.streaming,
                  ),
                  const SizedBox(width: 9),
                  Text(
                    'Lumen',
                    style: appText(
                      size: 11.5,
                      weight: FontWeight.w600,
                      color: scheme.onSurface.withValues(alpha: 0.5),
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          if (message.steps.isNotEmpty || message.running != null)
            StepGroup(
              steps: message.steps,
              accent: accent,
              onOpenStep: onOpenStep,
              running: message.running,
            ),
          // A reminder the model just set gets a card of its own, with the
          // time it will ring and a way to drop it, rather than only a line of
          // text he would have to trust.
          for (final ToolStep step in message.steps)
            if (step.ok && step.action == 'reminder_set')
              if (_reminderIdOf(step) case final int id)
                ReminderCard(
                  line: _reminderLineOf(step),
                  accent: accent,
                  reminderId: id,
                  onCancel: onCancelReminder,
                ),
          if (message.text.isEmpty && message.streaming)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ThinkingLine(started: message.createdAt, accent: accent),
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
            // A voice note the model sent lives here, above the words it
            // says, so the two read as one reply.
            if (message.attachments.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: message.attachments.map((Attachment a) {
                    if (VoiceNotes.isNote(a.name)) {
                      return VoiceNoteChip(path: a.path, accent: accent);
                    }
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.onSurface.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.insert_drive_file_outlined,
                            size: 15,
                            color: scheme.onSurface,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            a.name,
                            style: appText(size: 12.5, color: scheme.onSurface),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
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
          if (message.sources.isNotEmpty && !message.streaming)
            _SourcesRow(sources: message.sources, accent: accent),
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
          if (message.cutOff && !message.streaming && message.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: <Widget>[
                  Icon(Icons.content_cut_rounded, size: 14, color: accent),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      l.cutOffNote,
                      style: appText(size: 11.5, color: accent),
                    ),
                  ),
                  if (onContinue != null)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onContinue!();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: dark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: accent.withValues(alpha: dark ? 0.6 : 0.35),
                          ),
                        ),
                        child: Text(
                          l.continueLabel,
                          style: appText(
                            size: 12,
                            weight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (!message.streaming && message.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: <Widget>[
                  _MiniIcon(
                    icon: Icons.content_copy_rounded,
                    label: l.copy,
                    color: scheme.onSurface.withValues(alpha: 0.38),
                    onTap: () => copyWords(
                      ScaffoldMessenger.of(context),
                      l,
                      message.text,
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
                  ValueListenableBuilder<String?>(
                    valueListenable: Voice.instance.speakingText,
                    builder: (BuildContext context, String? talking, _) {
                      final bool mine =
                          talking != null &&
                          talking == Voice.speakable(message.text);
                      return _MiniIcon(
                        icon: mine
                            ? Icons.stop_circle_outlined
                            : Icons.volume_up_outlined,
                        label: mine ? l.stopSpeak : l.speakLabel,
                        active: mine,
                        color: mine
                            ? accent
                            : scheme.onSurface.withValues(alpha: 0.38),
                        onTap: () => mine
                            ? Voice.instance.stop()
                            : onSpeak(message.text),
                      );
                    },
                  ),
                  const SizedBox(width: 2),
                  _MiniIcon(
                    icon: Icons.ios_share_rounded,
                    label: l.shareLabel,
                    color: scheme.onSurface.withValues(alpha: 0.38),
                    onTap: () => shareWords(context, l, message.text),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Once per outgoing user message, beside its bubble. No chat data or send
/// status changes, and old messages never replay the ornament on scroll.
class _SendBeat extends StatefulWidget {
  const _SendBeat({required this.message, required this.child});

  final ChatMessage message;
  final Widget child;

  @override
  State<_SendBeat> createState() => _SendBeatState();
}

class _SendBeatState extends State<_SendBeat> {
  late final bool _play =
      DateTime.now().difference(widget.message.createdAt) <
      const Duration(seconds: 2);

  @override
  Widget build(BuildContext context) {
    if (!_play) return widget.child;
    final Color clay = HomeColors.of(Theme.of(context).brightness).signal;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        widget.child,
        PositionedDirectional(
          end: -19,
          bottom: 7,
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1050),
              onEnd: () => widget.message.showSendMotion = false,
              builder: (context, time, child) => time == 1
                  ? const SizedBox.shrink()
                  : Opacity(
                      opacity: ((1 - time) / .24).clamp(0.0, 1.0),
                      child: child,
                    ),
              child: LumenMotion(
                'sent',
                color: clay,
                width: 24,
                height: 20,
                mirrorInRtl: true,
                fallback: const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    widget.message.showSendMotion = false;
    super.dispose();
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

/// A short accent bar above a message that matched the in-app search.
class _MatchMark extends StatelessWidget {
  const _MatchMark({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        width: 26,
        height: 2.5,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// The pages a searched answer was built from: quiet domain rows under the
/// reply, each one opening in the browser.
class _SourcesRow extends StatelessWidget {
  const _SourcesRow({required this.sources, required this.accent});

  final List<SourceRef> sources;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final L10n l = L10nScope.of(context);
    final List<SourceRef> shown = sources.take(4).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            l.sourcesLabel,
            style: appText(
              size: 10.5,
              color: scheme.onSurface.withValues(alpha: 0.35),
              weight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: shown.map((SourceRef s) {
              final String label = s.domain.isEmpty ? s.title : s.domain;
              return InkWell(
                onTap: () async {
                  final Uri? uri = Uri.tryParse(s.url);
                  if (uri == null) return;
                  HapticFeedback.selectionClick();
                  try {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  } catch (_) {
                    // A phone with no browser is not a crash.
                  }
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: scheme.onSurface.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.link_rounded,
                        size: 12,
                        color: accent.withValues(alpha: 0.8),
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textDirection: TextDirection.ltr,
                          style: appText(
                            size: 11.5,
                            color: scheme.onSurface.withValues(alpha: 0.62),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// A day heading between messages: today, yesterday, or the date, so a long
/// conversation has landmarks instead of one unbroken column.
class _DayLabel extends StatelessWidget {
  const _DayLabel({required this.at, required this.scheme});

  final DateTime at;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime day = DateTime(at.year, at.month, at.day);
    final int diff = today.difference(day).inDays;
    final String label = diff == 0
        ? l.today
        : (diff == 1 ? l.yesterday : '${at.day}/${at.month}/${at.year}');
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 14),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: scheme.onSurface.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            label,
            style: appText(
              size: 10.5,
              weight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.45),
            ),
          ),
        ),
      ),
    );
  }
}

/// The find bar: a query, how many matches it has, and arrows that walk them
/// in order, wrapping at the ends.
class _FindBar extends StatelessWidget {
  const _FindBar({
    required this.controller,
    required this.accent,
    required this.count,
    required this.index,
    required this.onChanged,
    required this.onPrev,
    required this.onNext,
    required this.onClose,
  });

  final TextEditingController controller;
  final Color accent;
  final int count;
  final int index;
  final VoidCallback onChanged;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final String counter = controller.text.trim().isEmpty
        ? ''
        : (count == 0
              ? l.findNoMatches
              : '${(index % (count == 0 ? 1 : count)) + 1} ${l.matchOf} $count');
    return Container(
      height: 46,
      padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
      decoration: BoxDecoration(
        color: dark ? Palette.surface : Palette.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: dark ? Palette.stroke : const Color(0x11000000),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: dark ? const Color(0x33000000) : const Color(0x14000000),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.search_rounded,
            size: 18,
            color: scheme.onSurface.withValues(alpha: 0.4),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const Key('chat-find'),
              controller: controller,
              autofocus: true,
              onChanged: (_) => onChanged(),
              style: appText(size: 14, color: scheme.onSurface),
              cursorColor: accent,
              decoration: InputDecoration.collapsed(
                hintText: l.findInChat,
                hintStyle: appText(
                  size: 14,
                  color: scheme.onSurface.withValues(alpha: 0.35),
                ),
              ),
            ),
          ),
          if (counter.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 6, end: 2),
              child: Text(
                counter,
                style: appText(
                  size: 11.5,
                  color: scheme.onSurface.withValues(alpha: 0.45),
                ),
              ),
            ),
          IconButton(
            onPressed: count == 0 ? null : onPrev,
            icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 20),
            color: scheme.onSurface.withValues(alpha: 0.6),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: count == 0 ? null : onNext,
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
            color: scheme.onSurface.withValues(alpha: 0.6),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 18),
            color: scheme.onSurface.withValues(alpha: 0.6),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

/// Sits just above the composer while a message is being rewritten, so the
/// next send is obviously an edit and not a new line in the conversation.
class _EditBanner extends StatelessWidget {
  const _EditBanner({
    required this.label,
    required this.cancelLabel,
    required this.accent,
    required this.onCancel,
  });

  final String label;
  final String cancelLabel;
  final Color accent;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 0),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 8, 6),
        decoration: BoxDecoration(
          color: dark ? Palette.surfaceAlt : Palette.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.edit_outlined, size: 15, color: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: appText(size: 13, color: scheme.onSurface),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: onCancel,
              style: TextButton.styleFrom(
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                foregroundColor: accent,
              ),
              child: Text(
                cancelLabel,
                style: appText(size: 12.5, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A picture from the conversation, full screen, over a warm near-black.
class _ImageViewer extends StatelessWidget {
  const _ImageViewer({required this.path, required this.name});

  final String path;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Center(
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 4,
                    child: Image.file(File(path), fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              top: 8,
              end: 12,
              child: Material(
                color: const Color(0x33FFFFFF),
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.of(context).pop(),
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: Color(0xFFF4F0E8),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The strip that takes over above the composer once messages are picked:
/// how many, then copy, forward, delete and a way out.
class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.count,
    required this.accent,
    required this.copyLabel,
    required this.forwardLabel,
    required this.deleteLabel,
    required this.closeLabel,
    required this.onCopy,
    required this.onForward,
    required this.onDelete,
    required this.onClose,
  });

  final String count;
  final Color accent;
  final String copyLabel;
  final String forwardLabel;
  final String deleteLabel;
  final String closeLabel;
  final VoidCallback onCopy;
  final VoidCallback onForward;
  final VoidCallback onDelete;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    Widget action(
      IconData icon,
      String label,
      VoidCallback tap, {
      Color? tint,
    }) {
      return IconButton(
        onPressed: tap,
        tooltip: label,
        iconSize: 20,
        visualDensity: VisualDensity.compact,
        color: tint ?? scheme.onSurface,
        icon: Icon(icon),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 0),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 4, 4),
        decoration: BoxDecoration(
          color: dark ? Palette.surfaceAlt : Palette.surfaceLight,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                count,
                style: appText(
                  size: 13,
                  weight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            action(Icons.content_copy_rounded, copyLabel, onCopy),
            action(Icons.forward_rounded, forwardLabel, onForward),
            action(
              Icons.delete_outline_rounded,
              deleteLabel,
              onDelete,
              tint: scheme.error,
            ),
            action(Icons.close_rounded, closeLabel, onClose),
          ],
        ),
      ),
    );
  }
}

/// The reminder id the app wrote into the tool result, so the card can cancel
/// exactly that reminder.
int? _reminderIdOf(ToolStep step) {
  final RegExpMatch? m = RegExp(
    r'(?:رقم التذكير|reminder)\D{0,4}(\d+)',
  ).firstMatch(step.detail ?? '');
  if (m == null) return null;
  return int.tryParse(m.group(1) ?? '');
}

/// The line under the card title: what it will say and when.
String _reminderLineOf(ToolStep step) {
  String line = (step.detail ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  line = line.replaceFirst(RegExp(r'^(تم|نجح)\s*[:：]\s*'), '');
  line = line.replaceAll(RegExp(r'\s*\(?رقم التذكير\s*\d+\)?'), '');
  if (line.length > 140) line = '${line.substring(0, 140)}…';
  return line;
}

/// A recorded voice note in a message: tap to play it back from the phone.
class VoiceNoteChip extends StatefulWidget {
  const VoiceNoteChip({super.key, required this.path, required this.accent});

  final String path;
  final Color accent;

  @override
  State<VoiceNoteChip> createState() => _VoiceNoteChipState();
}

class _VoiceNoteChipState extends State<VoiceNoteChip> {
  bool _playing = false;
  StreamSubscription<PlayerState>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = VoiceNotes.instance.playerState.listen((PlayerState state) {
      if (!mounted) return;
      final bool playing =
          state.playing && state.processingState != ProcessingState.completed;
      if (playing != _playing) setState(() => _playing = playing);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    return GestureDetector(
      onTap: () => VoiceNotes.instance.play(widget.path),
      child: Container(
        width: 190,
        padding: const EdgeInsets.fromLTRB(10, 9, 14, 9),
        decoration: BoxDecoration(
          color: dark ? Palette.surface : Palette.surfaceLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: dark ? Palette.stroke : const Color(0x14000000),
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: widget.accent.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 18,
                color: widget.accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    L10nScope.of(context).voiceNoteTitle,
                    style: appText(
                      size: 13,
                      weight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    L10nScope.of(context).voiceNotePlayHint,
                    style: appText(size: 11.5, color: dim),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
