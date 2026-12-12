import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'chat_page.dart';
import 'settings/models_page.dart';
import 'settings/settings_page.dart';
import 'widgets/app_drawer.dart';
import 'widgets/app_shell.dart';
import 'widgets/common.dart';
import 'widgets/composer.dart';
import 'widgets/greeting.dart';
import 'widgets/pickers.dart';
import 'workspace_page.dart';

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

  void _go(int index) {
    switch (index) {
      case 0:
        setState(() => _drawerOpen = true);
        break;
      case 1:
        Navigator.of(context).push<void>(
          GlassPageRoute(builder: (BuildContext context) => WorkspacePage(state: widget.state)),
        );
        break;
      case 2:
        Navigator.of(context).push<void>(
          GlassPageRoute(builder: (BuildContext context) => ModelsPage(state: widget.state)),
        );
        break;
      case 3:
        Navigator.of(context).push<void>(
          GlassPageRoute(builder: (BuildContext context) => SettingsPage(state: widget.state)),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color fg = dark ? Palette.text : Palette.textLight;

    return Stack(
      children: <Widget>[
        AppScaffold(
          showTopBar: false,
          body: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                child: Row(
                  children: <Widget>[
                    AppIconButton(
                      icon: Icons.menu_rounded,
                      onPressed: () => setState(() => _drawerOpen = true),
                      semanticLabel: l.recentChats,
                    ),
                    const Spacer(),
                    AppIconButton(
                      icon: Icons.add_rounded,
                      onPressed: _startChat,
                      semanticLabel: l.newChat,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  children: <Widget>[
                    const Spacer(flex: 5),
                    AppMark(size: 64, accent: _accent),
                    const SizedBox(height: 22),
                    RotatingGreeting(
                      accent: _accent,
                      color: fg,
                      phrases: <String>[
                        l.greetingMorning,
                        l.greetingToday,
                        l.greetingBuild,
                        l.greetingAsk,
                      ],
                    ),
                    const Spacer(flex: 4),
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
                hintText: l.composerHint,
              ),
            ],
          ),
          bottomBar: AppNavBar(
            index: 0,
            onSelected: _go,
            items: <AppNavItem>[
              AppNavItem(icon: Icons.chat_bubble_outline_rounded, activeIcon: Icons.chat_bubble_rounded, label: l.recentChats),
              AppNavItem(icon: Icons.folder_outlined, activeIcon: Icons.folder_rounded, label: l.workspace),
              AppNavItem(icon: Icons.memory_outlined, activeIcon: Icons.memory_rounded, label: l.models),
              AppNavItem(icon: Icons.settings_outlined, activeIcon: Icons.settings_rounded, label: l.settings),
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
