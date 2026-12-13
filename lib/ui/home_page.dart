import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import 'workspace_page.dart';
import 'settings/models_page.dart';
import 'widgets/home_composer.dart';
import 'widgets/prayer_card.dart';
import 'widgets/today_line.dart';
import 'widgets/add_to_chat_sheet.dart';
import 'widgets/voice_note_sheet.dart';
import 'widgets/model_sheet.dart';
import 'widgets/starburst.dart';

/// The home screen, built to the Claude mobile reference: the mark and the
/// menu at the top, the burst and the welcome line in the middle of the page,
/// and one large composer card at the bottom with the pill row inside it.
///
/// The reference has no bottom bar, so everything the old bar carried (chats,
/// workspace, models, settings) lives in the drawer behind the menu.
///
/// Motion here is small and slow on purpose. On arrival the four things that
/// make up the screen rise in order, the burst blooms, and then the page is
/// still: the only thing that keeps moving is the burst, and only while the
/// field is empty and quiet. With the keyboard up the middle of the page steps
/// aside, so the card sits directly above the keys instead of being squeezed
/// between them and the burst.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.state});

  final AppState state;

  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  final List<Attachment> _attachments = <Attachment>[];
  final SpeechToText _speech = SpeechToText();
  bool _drawerOpen = false;
  bool _listening = false;
  bool _sendWhenVoiceStops = false;
  bool _search = false;

  /// One clock for the whole entrance. Each piece of the screen rides its own
  /// slice of it, so the order is fixed and the total stays under 800ms.
  /// The chat that took over this screen after the first message, so
  /// sending from home never pushes a new page.
  String? _liveId;

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  );
  late final CurvedAnimation _aBar = _slice(0, .30);
  late final CurvedAnimation _aBurst = _slice(.06, .48);
  late final CurvedAnimation _aHead = _slice(.16, .60);
  late final CurvedAnimation _aLine = _slice(.34, .72);
  late final CurvedAnimation _aCard = _slice(.20, .82);

  CurvedAnimation _slice(double begin, double end) => CurvedAnimation(
    parent: _intro,
    curve: Interval(begin, end, curve: Curves.easeOutCubic),
  );

  @override
  void initState() {
    super.initState();
    _intro.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _intro.dispose();
    _aBar.dispose();
    _aBurst.dispose();
    _aHead.dispose();
    _aLine.dispose();
    _aCard.dispose();
    _speech.stop();
    super.dispose();
  }

  Future<void> _startChat() async {
    HapticFeedback.selectionClick();
    final String message = _controller.text;
    if (message.trim().isEmpty && _attachments.isEmpty) return;
    final Conversation conv = widget.state.createConversation();
    final List<Attachment> attachments = List<Attachment>.of(_attachments);
    _controller.clear();
    setState(_attachments.clear);
    _focus.unfocus();
    HapticFeedback.lightImpact();
    if (!mounted) return;
    widget.state.send(message, attachments: attachments, webSearch: _search);
    // Stay here: the conversation replaces the greeting on this same screen
    // instead of a new page sliding in over it.
    setState(() => _liveId = conv.id);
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

  /// The plus opens the add-to-chat sheet: real pickers, a real web-search
  /// switch, and rows that lead somewhere.
  Future<void> _showAddSheet() async {
    HapticFeedback.selectionClick();
    await AddToChatSheet.show(
      context,
      webSearch: _search,
      projectName: '',
      onWebSearch: (bool v) => setState(() => _search = v),
      onFiles: _attachFile,
      onPhotos: _attachImage,
      onCamera: _attachCamera,
      onVoice: _attachVoiceNote,
      onProject: _openWorkspace,
      onConnectors: _openModels,
    );
  }

  /// A voice note goes into the message as an audio attachment: recorded on
  /// the phone, played back from the phone, nothing uploaded anywhere.
  Future<void> _attachVoiceNote() async {
    final String? path = await VoiceNoteSheet.show(context);
    if (path == null || !mounted) return;
    final String name = path.split('/').last;
    setState(() {
      _attachments.add(Attachment(path: path, name: name, isImage: false));
    });
  }

  Future<void> _attachCamera() async {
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

  void _openWorkspace() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => WorkspacePage(state: widget.state),
      ),
    );
  }

  void _openModels() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => ModelsPage(state: widget.state),
      ),
    );
  }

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

  /// Screenshot harness seam: a headless test cannot open a microphone, so the
  /// recording state is set here. Everything drawn in that state is the real
  /// widget path the mic drives on the phone.
  @visibleForTesting
  void debugSetListening(bool value) {
    setState(() {
      _listening = value;
      _sendWhenVoiceStops = value;
    });
  }

  void _openDrawer() {
    _focus.unfocus();
    HapticFeedback.selectionClick();
    setState(() => _drawerOpen = true);
  }

  /// Fade plus a short rise, driven by the entrance clock.
  Widget _rise(CurvedAnimation a, Widget child, {double dy = 10}) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return FadeTransition(
      opacity: a,
      child: AnimatedBuilder(
        animation: a,
        builder: (BuildContext context, Widget? c) => Transform.translate(
          offset: Offset(0, (1 - a.value) * dy),
          child: c,
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String? live = _liveId;
    if (live != null) {
      return ChatPage(
        state: widget.state,
        conversationId: live,
        onExit: () => setState(() => _liveId = null),
      );
    }
    final L10n l = L10nScope.of(context);
    final HomeColors h = HomeColors.of(Theme.of(context).brightness);
    final String name = widget.state.settings.userName.trim();
    final String welcome = name.isEmpty ? l.homeWelcome : l.welcomeName(name);
    // Landscape and a big text scale leave very little height between the bar
    // and the composer, so the panel's breathing room and the hero both give
    // way instead of overflowing.
    final double screenHeight = MediaQuery.sizeOf(context).height;
    final bool tight = screenHeight < 520;
    // The keyboard takes the middle of the page with it: the hero steps out of
    // the way and the card drops its generous margins so it sits right above
    // the keys.
    final bool typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bool calm =
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false) || typing;
    final double panelTop = typing ? 12 : (tight ? 10 : 44);
    final double panelBottom = typing ? 10 : (tight ? 10 : 30);

    return Stack(
      children: <Widget>[
        AppScaffold(
          showTopBar: false,
          safeBottom: !typing,
          background: h.page,
          body: Column(
            children: <Widget>[
              _rise(
                _aBar,
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 12, 0),
                  child: Row(
                    // Menu first, mark last: in RTL the row starts at the
                    // right, so the drawer button lands on the right edge the
                    // way an Arabic app puts it, and on the left in English.
                    children: <Widget>[
                      IconButton(
                        onPressed: _openDrawer,
                        icon: Icon(Icons.menu_rounded, size: 24, color: h.ink),
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints.tightFor(
                          width: 44,
                          height: 44,
                        ),
                        visualDensity: VisualDensity.compact,
                        splashRadius: 22,
                        tooltip: l.recentChats,
                      ),
                      const Spacer(),
                      AppMark(size: 26, accent: h.burst),
                    ],
                  ),
                ),
                dy: 6,
              ),
              Expanded(
                child: IgnorePointer(
                  ignoring: typing,
                  child: AnimatedOpacity(
                    opacity: typing ? 0 : 1,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              _rise(
                                _aBurst,
                                BreathingBurst(
                                  size: 39,
                                  color: h.burst,
                                  alive: !calm && !_focus.hasFocus,
                                ),
                                dy: 8,
                              ),
                              const SizedBox(height: 17),
                              _rise(
                                _aHead,
                                Text(
                                  welcome,
                                  textAlign: TextAlign.center,
                                  style: appSerif(
                                    // The Arabic face needs a little more size
                                    // than the Latin one to carry the same
                                    // weight on the page.
                                    size: l.arabic ? 24 : 21,
                                    weight: FontWeight.w500,
                                    color: h.ink,
                                    height: 1.22,
                                    // Letterspacing would break the joins in
                                    // Arabic, so it is Latin-only.
                                    letterSpacing: l.arabic ? null : -0.2,
                                  ),
                                ),
                              ),
                              _rise(
                                _aHead,
                                const TodayLine(),
                                dy: 8,
                              ),
                              const SizedBox(height: 18),
                              _rise(
                                _aHead,
                                _Suggestions(
                                  onPick: (String text) {
                                    _controller.text = text;
                                    _controller.selection =
                                        TextSelection.collapsed(
                                      offset: text.length,
                                    );
                                    _focus.requestFocus();
                                  },
                                ),
                                dy: 10,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              AnimatedOpacity(
                opacity: typing ? 0 : 1,
                duration: const Duration(milliseconds: 180),
                child: Container(height: 1, color: h.hairline),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                child: PrayerCard(),
              ),
              _rise(
                _aCard,
                AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.fromLTRB(16, panelTop, 16, panelBottom),
                  child: HomeComposer(
                    controller: _controller,
                    focusNode: _focus,
                    modelName: widget.state.activeProvider.model,
                    streaming: widget.state.streaming,
                    searchOn: _search,
                    listening: _listening,
                    onToggleSearch: () => setState(() => _search = !_search),
                    onSend: _startChat,
                    onStop: widget.state.stopStreaming,
                    onAttach: _showAddSheet,
                    onPickModel: () => ModelSheet.show(context, widget.state),
                    onVoice: () => _voice(sendWhenDone: true),
                    onDictate: () => _voice(sendWhenDone: false),
                    effort: widget.state.settings.maxTokens <= 1024
                        ? 0
                        : (widget.state.settings.maxTokens <= 2560 ? 1 : 2),
                    onCycleEffort: () {
                      final int now = widget.state.settings.maxTokens <= 1024
                          ? 0
                          : (widget.state.settings.maxTokens <= 2560 ? 1 : 2);
                      final int next = (now + 1) % 3;
                      setState(() {});
                      widget.state.updateSettings(
                        widget.state.settings.copyWith(
                          maxTokens: next == 0 ? 800 : (next == 1 ? 2048 : 4096),
                        ),
                      );
                    },
                    attachments: _attachments,
                    onRemoveAttachment: (Attachment a) =>
                        setState(() => _attachments.remove(a)),
                  ),
                ),
                dy: 18,
              ),
            ],
          ),
        ),
        AppDrawerOverlay(
          open: _drawerOpen,
          accent: h.burst,
          state: widget.state,
          onClose: () {
            HapticFeedback.selectionClick();
            setState(() => _drawerOpen = false);
          },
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

/// The burst, breathing. It draws one slow breath every ten seconds, and only
/// while the page is idle: no field focus, no keyboard, no reduced-motion
/// setting. The breath is 3.5% of the mark's size, which reads as alive at
/// arm's length and never as a spinner.
class BreathingBurst extends StatefulWidget {
  const BreathingBurst({
    super.key,
    required this.size,
    required this.color,
    required this.alive,
  });

  final double size;
  final Color color;
  final bool alive;

  @override
  State<BreathingBurst> createState() => _BreathingBurstState();
}

class _BreathingBurstState extends State<BreathingBurst>
    with SingleTickerProviderStateMixin {
  static const Duration _rest = Duration(milliseconds: 6200);
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _later(const Duration(milliseconds: 3400));
  }

  void _later(Duration d) {
    _wait?.cancel();
    _wait = Timer(d, _breath);
  }

  Future<void> _breath() async {
    if (!mounted) return;
    if (!widget.alive) {
      _later(_rest);
      return;
    }
    await _c.forward(from: 0);
    if (!mounted) return;
    await _c.reverse();
    if (!mounted) return;
    _later(_rest);
  }

  @override
  void dispose() {
    _wait?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (BuildContext context, Widget? child) => Transform.scale(
      scale: 1 + 0.035 * Curves.easeInOut.transform(_c.value),
      child: child,
    ),
    child: Starburst(size: widget.size, color: widget.color),
  );
}

/// Three things he can tap instead of wondering what to say. They only fill the
/// composer, so nothing is sent behind his back.
class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.onPick});

  final void Function(String text) onPick;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final List<String> items = <String>[
      l.suggestApi,
      l.suggestPage,
      l.suggestAccount,
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Wrap(
      spacing: 7,
      runSpacing: 7,
      alignment: WrapAlignment.center,
      children: <Widget>[
        for (final String text in items)
          Material(
            color: dark ? Palette.surface : Palette.surfaceLight,
            borderRadius: BorderRadius.circular(999),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => onPick(text),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: dark ? Palette.stroke : const Color(0x11000000),
                  ),
                ),
                child: Text(
                  text,
                  style: appText(
                    size: 11.5,
                    weight: FontWeight.w500,
                    color: ink,
                  ),
                ),
              ),
            ),
          ),
      ],
      ),
    );
  }
}
