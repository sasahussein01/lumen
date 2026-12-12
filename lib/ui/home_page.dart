import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'chat_page.dart';
import 'widgets/app_drawer.dart';
import 'widgets/common.dart';
import 'widgets/composer.dart';
import 'widgets/motion.dart';
import 'widgets/pickers.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.state});

  final AppState state;

  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  final TextEditingController _controller = TextEditingController();
  final List<Attachment> _attachments = <Attachment>[];
  bool _drawerOpen = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color get _accent => accentColorOf(widget.state.settings.accent);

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

  Future<void> _startChat({String? text}) async {
    final Conversation conv = widget.state.createConversation();
    final String message = text ?? _controller.text;
    final List<Attachment> attachments = List<Attachment>.of(_attachments);
    _controller.clear();
    setState(_attachments.clear);
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      GlassPageRoute(
        builder: (BuildContext context) => ChatPage(state: widget.state, conversationId: conv.id),
      ),
    );
    if (message.trim().isNotEmpty || attachments.isNotEmpty) {
      widget.state.send(message, attachments: attachments);
    }
  }

  Future<void> _openChat(Conversation conv) async {
    widget.state.activeId = conv.id;
    await Navigator.of(context).push<void>(
      GlassPageRoute(
        builder: (BuildContext context) => ChatPage(state: widget.state, conversationId: conv.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Brightness brightness = Theme.of(context).brightness;
    final List<Conversation> chats = widget.state.conversations;

    return Stack(
      children: <Widget>[
        GlassScaffold(
          background: AppBackground(accent: _accent, brightness: brightness),
          contentAwareBrightness: true,
          appBar: GlassAppBar(
            leading: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: AppMark(size: 32, accent: _accent),
            ),
            actions: <Widget>[
              GlassIconButton(
                icon: const Icon(Icons.menu_rounded, size: 22),
                onPressed: () => setState(() => _drawerOpen = true),
                buttonSize: GlassButtonSize.small,
                semanticLabel: l.settings,
              ),
            ],
          ),
          body: Column(
            children: <Widget>[
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 96, 18, 8),
                  children: <Widget>[
                    const SizedBox(height: 26),
                    _WelcomeBlock(
                      accent: _accent,
                      userName: widget.state.settings.userName,
                      greeting: l.newChatHint,
                      arabic: l.arabic,
                    ),
                    if (chats.isNotEmpty) ...<Widget>[
                      SectionLabel(text: l.recentChats),
                      GlassGroupedSection(
                        surfaceStyle: GlassSurfaceStyle.solid,
                        children: chats.take(5).map((Conversation conv) {
                          final ChatMessage? last = conv.lastMessage;
                          return GlassListTile(
                            leading: Icon(Icons.chat_bubble_outline_rounded, size: 20, color: _accent),
                            title: Text(
                              conv.title.isEmpty ? l.newChat : conv.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: appText(size: 15, weight: FontWeight.w500, color: scheme.onSurface),
                            ),
                            subtitle: Text(
                              last == null ? l.newChatHint : last.text.replaceAll('\n', ' '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: appText(
                                size: 12.5,
                                color: scheme.onSurface.withValues(alpha: 0.55),
                              ),
                            ),
                            trailing: CupertinoChevron(color: scheme.onSurface.withValues(alpha: 0.3)),
                            onTap: () => _openChat(conv),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
              Composer(
                controller: _controller,
                accent: _accent,
                modelName: widget.state.activeProvider.model,
                onSend: _startChat,
                onStop: widget.state.stopStreaming,
                onAttach: _pickImage,
                onPickModel: () => openModelPicker(context, widget.state),
                attachments: _attachments,
                onRemoveAttachment: (Attachment a) => setState(() => _attachments.remove(a)),
                streaming: widget.state.streaming,
                hintText: l.newChatHint,
              ),
            ],
          ),
        ),
        AppDrawerOverlay(
          open: _drawerOpen,
          accent: _accent,
          state: widget.state,
          onClose: () => setState(() => _drawerOpen = false),
          onNewChat: () {
            setState(() => _drawerOpen = false);
            _startChat();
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

class _WelcomeBlock extends StatelessWidget {
  const _WelcomeBlock({
    required this.accent,
    required this.userName,
    required this.greeting,
    required this.arabic,
  });

  final Color accent;
  final String userName;
  final String greeting;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String first = userName.trim().isEmpty ? '' : userName.trim().split(RegExp(r'\s+')).first;
    return FadeSlideIn(
      child: Column(
        children: <Widget>[
          AppMark(size: 66, accent: accent),
          const SizedBox(height: 20),
          Text(
            arabic ? 'أهلاً، $first' : 'Welcome, $first',
            textAlign: TextAlign.center,
            style: appText(size: 30, weight: FontWeight.w500, color: scheme.onSurface, height: 1.25),
          ),
          const SizedBox(height: 8),
          Text(
            greeting,
            textAlign: TextAlign.center,
            style: appText(
              size: 14,
              color: scheme.onSurface.withValues(alpha: 0.55),
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}
