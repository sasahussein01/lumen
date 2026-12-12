import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'chat_page.dart';
import 'widgets/app_drawer.dart';
import 'widgets/app_shell.dart';
import 'widgets/common.dart';
import 'widgets/home_composer.dart';
import 'widgets/pickers.dart';
import 'widgets/starburst.dart';

/// The home screen, built to the Claude mobile reference: the mark and the
/// menu at the top, the burst and the welcome line in the middle of the page,
/// and one large composer card at the bottom with the pill row inside it.
///
/// The reference has no bottom bar, so everything the old bar carried (chats,
/// workspace, models, settings) lives in the drawer behind the menu.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.state});

  final AppState state;

  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  final TextEditingController _controller = TextEditingController();
  final List<Attachment> _attachments = <Attachment>[];
  final SpeechToText _speech = SpeechToText();
  bool _drawerOpen = false;
  bool _listening = false;
  bool _sendWhenVoiceStops = false;
  bool _search = false;

  @override
  void dispose() {
    _controller.dispose();
    _speech.stop();
    super.dispose();
  }

  Future<void> _startChat() async {
    final String message = _controller.text;
    if (message.trim().isEmpty && _attachments.isEmpty) return;
    final Conversation conv = widget.state.createConversation();
    final List<Attachment> attachments = List<Attachment>.of(_attachments);
    _controller.clear();
    setState(_attachments.clear);
    if (!mounted) return;
    widget.state.send(
      message,
      attachments: attachments,
      webSearch: _search,
    );
    await Navigator.of(context).push<void>(
      GlassPageRoute(
        builder: (BuildContext context) =>
            ChatPage(state: widget.state, conversationId: conv.id),
      ),
    );
  }

  Future<void> _attachImage() async {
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

  Future<void> _attachVideo() async {
    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return;
    final String path = await widget.state.importImage(File(file.path));
    if (!mounted) return;
    setState(() {
      _attachments.add(Attachment(path: path, name: file.name, isImage: false));
    });
  }

  Future<void> _attachFile() async {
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

  /// The plus opens the same sheet the chat page uses: photo, video or file.
  Future<void> _showAttachSheet() async {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final L10n l = L10nScope.of(context);
    final String? choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        Widget row(IconData icon, String label, String value) => ListTile(
          leading: Icon(icon, color: scheme.onSurface, size: 22),
          title: Text(label, style: appText(size: 15, color: scheme.onSurface)),
          onTap: () => Navigator.of(ctx).pop(value),
        );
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
                    row(Icons.videocam_outlined, l.attachVideo, 'video'),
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
    if (choice == 'photo') await _attachImage();
    if (choice == 'video') await _attachVideo();
    if (choice == 'file') await _attachFile();
  }

  /// One listener for both round buttons. The black one sends what it heard
  /// when it stops; the outlined mic only fills the field.
  Future<void> _voice({required bool sendWhenDone}) async {
    final L10n l = L10nScope.of(context);
    if (_listening) {
      final bool send = _sendWhenVoiceStops;
      await _speech.stop();
      if (!mounted) return;
      setState(() {
        _listening = false;
        _sendWhenVoiceStops = false;
      });
      if (send) await _startChat();
      return;
    }
    if (!await _speech.initialize()) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.micUnavailable)));
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _listening = true;
      _sendWhenVoiceStops = sendWhenDone;
    });
    await _speech.listen(
      localeId: 'ar_EG',
      onResult: (SpeechRecognitionResult result) {
        if (!mounted) return;
        _controller.text = result.recognizedWords;
        _controller.selection = TextSelection.collapsed(
          offset: _controller.text.length,
        );
        setState(() {});
      },
    );
  }

  void _openChat(Conversation conv) {
    widget.state.activeId = conv.id;
    Navigator.of(context).push<void>(
      GlassPageRoute(
        builder: (BuildContext context) =>
            ChatPage(state: widget.state, conversationId: conv.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final HomeColors h = HomeColors.of(Theme.of(context).brightness);
    final String name = widget.state.settings.userName.trim();
    final String welcome = name.isEmpty ? l.homeWelcome : l.welcomeName(name);
    // Landscape and a big text scale leave very little height between the bar
    // and the composer, so the panel's breathing room and the hero both give
    // way instead of overflowing.
    final double screenHeight = MediaQuery.sizeOf(context).height;
    final bool tight = screenHeight < 520;
    final double panelTop = tight ? 10 : 44;
    final double panelBottom = tight ? 10 : 30;

    return Stack(
      children: <Widget>[
        AppScaffold(
          showTopBar: false,
          background: h.page,
          body: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 12, 0),
                child: Row(
                  // Menu first, mark last: in RTL the row starts at the right,
                  // so the drawer button lands on the right edge the way an
                  // Arabic app puts it, and on the left in English.
                  children: <Widget>[
                    IconButton(
                      onPressed: () => setState(() => _drawerOpen = true),
                      icon: Icon(Icons.menu_rounded, size: 24, color: h.ink),
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints.tightFor(
                        width: 40,
                        height: 40,
                      ),
                      visualDensity: VisualDensity.compact,
                      splashRadius: 20,
                      tooltip: l.recentChats,
                    ),
                    const Spacer(),
                    AppMark(size: 26, accent: h.burst),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Starburst(size: 39, color: h.burst),
                          const SizedBox(height: 17),
                          Text(
                            welcome,
                            textAlign: TextAlign.center,
                            style: appSerif(
                              // Amiri needs a little more size than the Latin
                              // serif to carry the same weight on the page.
                              size: l.arabic ? 24 : 21,
                              weight: FontWeight.w500,
                              color: h.ink,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Container(height: 1, color: h.hairline),
              Padding(
                padding: EdgeInsets.fromLTRB(16, panelTop, 16, panelBottom),
                child: HomeComposer(
                  controller: _controller,
                  modelName: widget.state.activeProvider.model,
                  streaming: widget.state.streaming,
                  searchOn: _search,
                  listening: _listening,
                  onToggleSearch: () =>
                      setState(() => _search = !_search),
                  onSend: _startChat,
                  onStop: widget.state.stopStreaming,
                  onAttach: _showAttachSheet,
                  onPickModel: () => openModelPicker(context, widget.state),
                  onVoice: () => _voice(sendWhenDone: true),
                  onDictate: () => _voice(sendWhenDone: false),
                  attachments: _attachments,
                  onRemoveAttachment: (Attachment a) =>
                      setState(() => _attachments.remove(a)),
                ),
              ),
            ],
          ),
        ),
        AppDrawerOverlay(
          open: _drawerOpen,
          accent: h.burst,
          state: widget.state,
          onClose: () => setState(() => _drawerOpen = false),
          onNewChat: () {
            setState(() => _drawerOpen = false);
            _controller.clear();
            setState(_attachments.clear);
          },
          onOpenChat: (Conversation conv) {
            setState(() => _drawerOpen = false);
            _openChat(conv);
          },
        ),
      ],
    );
  }
}
