
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../profile_page.dart';
import '../settings/models_page.dart';
import '../settings/settings_page.dart';
import '../workspace_page.dart';
import 'common.dart';

class AppDrawerOverlay extends StatefulWidget {
  const AppDrawerOverlay({
    super.key,
    required this.open,
    required this.accent,
    required this.state,
    required this.onClose,
    required this.onNewChat,
    required this.onOpenChat,
  });

  final bool open;
  final Color accent;
  final AppState state;
  final VoidCallback onClose;
  final VoidCallback onNewChat;
  final void Function(Conversation conversation) onOpenChat;

  @override
  State<AppDrawerOverlay> createState() => _AppDrawerOverlayState();
}

class _AppDrawerOverlayState extends State<AppDrawerOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  /// How far the panel has been dragged toward its closed edge.
  double _drag = 0;

  @override
  void initState() {
    super.initState();
    if (widget.open) _controller.value = 1;
  }

  @override
  void didUpdateWidget(covariant AppDrawerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.open && !oldWidget.open) _controller.forward();
    if (!widget.open && oldWidget.open) {
      _drag = 0;
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool visible = widget.open || _controller.value > 0.001;
    if (!visible) return const SizedBox.shrink();
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final double width = MediaQuery.sizeOf(context).width * 0.86;
    // Which way the panel leaves the screen: toward the start edge.
    final double away = Directionality.of(context) == TextDirection.rtl ? 1 : -1;

    return Stack(
      children: <Widget>[
        FadeTransition(
          // A scrim that dims, not a black wall: at 0.42 the page behind still
          // reads, so the drawer feels laid over the app rather than replacing
          // it. Warm near-black, never pure black.
          opacity: _curve.drive(
            Tween<double>(begin: 0, end: 0.42),
          ),
          child: GestureDetector(
            onTap: widget.onClose,
            child: Container(color: const Color(0xFF1B1917)),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(-1, 0),
              end: Offset.zero,
            ).animate(_curve),
            child: GestureDetector(
              onHorizontalDragUpdate: (DragUpdateDetails d) => setState(
                () => _drag = (_drag + d.delta.dx * away).clamp(0.0, width),
              ),
              onHorizontalDragEnd: (DragEndDetails d) {
                if (_drag > width * 0.28) {
                  setState(() => _drag = 0);
                  widget.onClose();
                } else {
                  setState(() => _drag = 0);
                }
              },
              child: Transform.translate(
                offset: Offset(_drag * away, 0),
                child: SizedBox(
              width: width > 380 ? 380 : width,
              child: ClipRRect(
                borderRadius: const BorderRadiusDirectional.only(
                  topEnd: Radius.circular(34),
                  bottomEnd: Radius.circular(34),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: Border(
                      right: BorderSide(
                        color: scheme.onSurface.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                  // Text inside a panel needs a Material ancestor, otherwise
                  // Flutter paints it in the yellow "missing style" error look.
                  child: Material(
                    type: MaterialType.transparency,
                    child: SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    'Lumen',
                                    style: appSerif(
                                      size: 34,
                                      color: scheme.onSurface,
                                      height: 1.1,
                                    ),
                                  ),
                                ),
                                GlassCloseButton(
                                  onPressed: widget.onClose,
                                  color: scheme.onSurface,
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),
                            _DrawerRow(
                              icon: Icons.forum_outlined,
                              label: l.recentChats,
                              accent: widget.accent,
                              onTap: widget.onClose,
                            ),
                            _DrawerRow(
                              icon: Icons.folder_open_rounded,
                              label: l.workspace,
                              accent: widget.accent,
                              onTap: () {
                                widget.onClose();
                                Navigator.of(context).push<void>(
                                  GlassPageRoute(
                                    builder: (BuildContext context) =>
                                        WorkspacePage(state: widget.state),
                                  ),
                                );
                              },
                            ),
                            _DrawerRow(
                              icon: Icons.memory_rounded,
                              label: l.models,
                              accent: widget.accent,
                              onTap: () {
                                widget.onClose();
                                Navigator.of(context).push<void>(
                                  GlassPageRoute(
                                    builder: (BuildContext context) =>
                                        ModelsPage(state: widget.state),
                                  ),
                                );
                              },
                            ),
                            _DrawerRow(
                              icon: Icons.settings_outlined,
                              label: l.settings,
                              accent: widget.accent,
                              onTap: () {
                                widget.onClose();
                                Navigator.of(context).push<void>(
                                  GlassPageRoute(
                                    builder: (BuildContext context) =>
                                        SettingsPage(state: widget.state),
                                  ),
                                );
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Divider(
                                color: scheme.onSurface.withValues(alpha: 0.08),
                                height: 1,
                              ),
                            ),
                            Container(
                              height: 40,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.onSurface.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: scheme.outline),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.search_rounded,
                                    size: 17,
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    l.searchChats,
                                    style: appText(
                                      size: 13.5,
                                      color: scheme.onSurface.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    l.recentChats,
                                    style: appText(
                                      size: 13,
                                      weight: FontWeight.w600,
                                      color: scheme.onSurface.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  '${widget.state.conversations.length}',
                                  style: appText(
                                    size: 12.5,
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: _RecentsList(
                                state: widget.state,
                                onOpenChat: widget.onOpenChat,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: GestureDetector(
                                    onTap: widget.onNewChat,
                                    child: Container(
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: scheme.onSurface,
                                        borderRadius: BorderRadius.circular(25),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: <Widget>[
                                          Text(
                                            l.newChat,
                                            style: appText(
                                              size: 15,
                                              weight: FontWeight.w600,
                                              color: scheme.surface,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Icon(
                                            Icons.add_rounded,
                                            size: 18,
                                            color: scheme.surface,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                GestureDetector(
                                  onTap: () {
                                    widget.onClose();
                                    Navigator.of(context).push<void>(
                                      GlassPageRoute(
                                        builder: (BuildContext context) =>
                                            ProfilePage(state: widget.state),
                                      ),
                                    );
                                  },
                                  child: AvatarCircle(
                                    settings: widget.state.settings,
                                    accent: widget.accent,
                                    size: 50,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () {
                                    widget.onClose();
                                    Navigator.of(context).push<void>(
                                      GlassPageRoute(
                                        builder: (BuildContext context) =>
                                            SettingsPage(state: widget.state),
                                      ),
                                    );
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Icon(
                                      Icons.settings_outlined,
                                      size: 21,
                                      color: scheme.onSurface.withValues(
                                        alpha: 0.6,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DrawerRow extends StatelessWidget {
  const _DrawerRow({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: appText(
                  size: 21,
                  weight: FontWeight.w500,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Icon(
              icon,
              size: 23,
              color: scheme.onSurface.withValues(alpha: 0.75),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentsList extends StatelessWidget {
  const _RecentsList({required this.state, required this.onOpenChat});

  final AppState state;
  final void Function(Conversation conversation) onOpenChat;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<Conversation> chats = state.conversations.take(9).toList();
    if (chats.isEmpty) {
      return Align(
        alignment: AlignmentDirectional.topStart,
        child: Text(
          L10nScope.of(context).noChatsTitle,
          style: appText(
            size: 13,
            color: scheme.onSurface.withValues(alpha: 0.4),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: chats.length,
      itemBuilder: (BuildContext context, int index) {
        final Conversation conv = chats[index];
        return InkWell(
          onTap: () => onOpenChat(conv),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    conv.title.isEmpty
                        ? L10nScope.of(context).newChat
                        : conv.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appText(
                      size: 14,
                      color: scheme.onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 17,
                  color: scheme.onSurface.withValues(alpha: 0.35),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
