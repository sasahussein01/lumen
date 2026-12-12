import 'dart:async';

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

  Color get _accent => accentColorOf(
    widget.state.settings.accent,
    dark: Theme.of(context).brightness == Brightness.dark,
  );

  /// Chat list previews should read as text, not as raw markdown.
  String _plainPreview(String text) {
    String out = text.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
    out = out.replaceAll(RegExp(r'[#*_>`]'), '');
    out = out.replaceAll(RegExp(r'\s+'), ' ').trim();
    return out.length <= 90 ? out : '${out.substring(0, 90)}...';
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

  Future<void> _startChat({String? text}) async {
    final Conversation conv = widget.state.createConversation();
    final String message = text ?? _controller.text;
    final List<Attachment> attachments = List<Attachment>.of(_attachments);
    _controller.clear();
    setState(_attachments.clear);
    if (!mounted) return;
    // The message goes into the conversation before the page opens, so the chat
    // page is never a blank new chat and typing itself never navigates.
    if (message.trim().isNotEmpty || attachments.isNotEmpty) {
      unawaited(widget.state.send(message, attachments: attachments));
    }
    await Navigator.of(context).push<void>(
      GlassPageRoute(
        builder: (BuildContext context) =>
            ChatPage(state: widget.state, conversationId: conv.id),
      ),
    );
  }

  Future<void> _openChat(Conversation conv) async {
    widget.state.activeId = conv.id;
    await Navigator.of(context).push<void>(
      GlassPageRoute(
        builder: (BuildContext context) =>
            ChatPage(state: widget.state, conversationId: conv.id),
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
          GlassPageRoute(
            builder: (BuildContext context) =>
                WorkspacePage(state: widget.state),
          ),
        );
        break;
      case 2:
        Navigator.of(context).push<void>(
          GlassPageRoute(
            builder: (BuildContext context) => ModelsPage(state: widget.state),
          ),
        );
        break;
      case 3:
        Navigator.of(context).push<void>(
          GlassPageRoute(
            builder: (BuildContext context) =>
                SettingsPage(state: widget.state),
          ),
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
                child: Stack(
                  children: <Widget>[
                    ListView(
                      // Room under the last row so the composer never sits on
                      // top of a chat he is trying to tap.
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 108),
                      children: <Widget>[
                        const SizedBox(height: 22),
                        Center(child: AppMark(size: 52, accent: _accent)),
                        const SizedBox(height: 8),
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
                        const SizedBox(height: 26),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: <Widget>[
                            _Suggestion(
                              label: l.suggestionExplain,
                              icon: Icons.lightbulb_outline_rounded,
                              onTap: () =>
                                  _startChat(text: l.suggestionExplain),
                              accent: _accent,
                            ),
                            _Suggestion(
                              label: l.suggestionBuild,
                              icon: Icons.terminal_rounded,
                              onTap: () => _startChat(text: l.suggestionBuild),
                              accent: _accent,
                            ),
                            _Suggestion(
                              label: l.suggestionWrite,
                              icon: Icons.edit_note_rounded,
                              onTap: () => _startChat(text: l.suggestionWrite),
                              accent: _accent,
                            ),
                          ],
                        ),
                        if (widget.state.conversations.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 34),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              l.recentChats,
                              style: appText(
                                size: 12,
                                weight: FontWeight.w600,
                                color: dark
                                    ? Palette.textFaint
                                    : Palette.textDimLight,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...widget.state.conversations.take(4).map((
                            Conversation conv,
                          ) {
                            return _RecentRow(
                              title: conv.title.isEmpty
                                  ? l.newChat
                                  : conv.title,
                              subtitle: _plainPreview(
                                conv.lastMessage?.text ?? '',
                              ),
                              accent: _accent,
                              onTap: () => _openChat(conv),
                            );
                          }),
                        ],
                      ],
                    ),
                    // A row that lands on the viewport edge would read as a
                    // sliced card, so the last few pixels fade out instead.
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 44,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                (dark ? Palette.bg : Palette.bgLight)
                                    .withValues(alpha: 0),
                                dark ? Palette.bg : Palette.bgLight,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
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
                onRemoveAttachment: (Attachment a) =>
                    setState(() => _attachments.remove(a)),
                streaming: widget.state.streaming,
                hintText: l.composerHint,
              ),
            ],
          ),
          bottomBar: AppNavBar(
            index: 0,
            onSelected: _go,
            items: <AppNavItem>[
              AppNavItem(
                icon: Icons.chat_bubble_outline_rounded,
                activeIcon: Icons.chat_bubble_rounded,
                label: l.recentChats,
              ),
              AppNavItem(
                icon: Icons.folder_outlined,
                activeIcon: Icons.folder_rounded,
                label: l.workspace,
              ),
              AppNavItem(
                icon: Icons.memory_outlined,
                activeIcon: Icons.memory_rounded,
                label: l.models,
              ),
              AppNavItem(
                icon: Icons.settings_outlined,
                activeIcon: Icons.settings_rounded,
                label: l.settings,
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

class _Suggestion extends StatelessWidget {
  const _Suggestion({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.accent,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color accent;

  @override
  Widget build(BuildContext context) =>
      AppChip(label: label, icon: icon, onTap: onTap);
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: dark ? Palette.surface : Palette.surfaceLight,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: dark ? Palette.stroke : const Color(0x11000000),
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.chat_bubble_outline_rounded, size: 16, color: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(
                        size: 14.5,
                        weight: FontWeight.w500,
                        color: dark ? Palette.text : Palette.textLight,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appText(
                          size: 12.5,
                          color: dark
                              ? Palette.textFaint
                              : Palette.textDimLight,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Icons.chevron_right_rounded
                    : Icons.chevron_left_rounded,
                size: 18,
                color: dark ? Palette.textFaint : Palette.textDimLight,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
