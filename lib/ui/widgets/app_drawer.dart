
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../backup.dart';
import '../archive_page.dart';
import '../starred_page.dart';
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

  /// The recents search: a real field, not a picture of one.
  final TextEditingController _search = TextEditingController();
  String _query = '';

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
                              icon: Icons.star_outline_rounded,
                              label: l.starredTitle,
                              accent: widget.accent,
                              onTap: () {
                                widget.onClose();
                                Navigator.of(context).push<void>(
                                  GlassPageRoute(
                                    builder: (BuildContext context) =>
                                        StarredPage(state: widget.state),
                                  ),
                                );
                              },
                            ),
                            _DrawerRow(
                              icon: Icons.archive_outlined,
                              label: l.archiveTitle,
                              accent: widget.accent,
                              onTap: () {
                                widget.onClose();
                                Navigator.of(context).push<void>(
                                  GlassPageRoute(
                                    builder: (BuildContext context) =>
                                        ArchivePage(state: widget.state),
                                  ),
                                );
                              },
                            ),
                            _DrawerRow(
                              icon: Icons.cloud_upload_outlined,
                              label: l.backupTitle,
                              accent: widget.accent,
                              onTap: () {
                                widget.onClose();
                                saveBackup(context, widget.state);
                              },
                            ),
                            _DrawerRow(
                              icon: Icons.settings_backup_restore_rounded,
                              label: l.restoreTitle,
                              accent: widget.accent,
                              onTap: () {
                                widget.onClose();
                                restoreBackup(context, widget.state);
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
                                  Expanded(
                                    child: TextField(
                                      key: const Key('drawer-search'),
                                      controller: _search,
                                      onChanged: (String v) =>
                                          setState(() => _query = v),
                                      style: appText(
                                        size: 13.5,
                                        color: scheme.onSurface,
                                      ),
                                      cursorColor: widget.accent,
                                      decoration: InputDecoration.collapsed(
                                        hintText: l.searchChats,
                                        hintStyle: appText(
                                          size: 13.5,
                                          color: scheme.onSurface.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (_query.isNotEmpty)
                                    GestureDetector(
                                      onTap: () {
                                        _search.clear();
                                        setState(() => _query = '');
                                      },
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: scheme.onSurface.withValues(
                                          alpha: 0.4,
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
                                  '${_query.isEmpty ? widget.state.visibleConversations.length : widget.state.visibleConversations.where((Conversation c) => _matches(c, _query)).length}',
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
                                query: _query,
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

/// Whether a chat answers the search: its title, its draft, or what was last
/// said in it.
bool _matches(Conversation c, String query) {
  final String q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  if (c.title.toLowerCase().contains(q)) return true;
  if (c.draft.toLowerCase().contains(q)) return true;
  final ChatMessage? last = c.lastMessage;
  return last != null && last.text.toLowerCase().contains(q);
}

class _RecentsList extends StatelessWidget {
  const _RecentsList({
    required this.state,
    required this.onOpenChat,
    required this.query,
  });

  final AppState state;
  final void Function(Conversation conversation) onOpenChat;
  final String query;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<Conversation> hits = state.visibleConversations
        .where((Conversation c) => _matches(c, query))
        .toList();
    if (hits.isEmpty) {
      return Align(
        alignment: AlignmentDirectional.topStart,
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            query.trim().isEmpty ? l.noChatsTitle : l.searchNoResults,
            style: appText(
              size: 13,
              color: scheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ),
      );
    }

    final List<Conversation> pinned = hits
        .where((Conversation c) => c.pinned)
        .toList();
    final List<Conversation> rest = hits
        .where((Conversation c) => !c.pinned)
        .toList();

    final List<Widget> rows = <Widget>[];
    if (pinned.isNotEmpty) {
      rows.add(_Header(text: l.pinnedLabel, scheme: scheme));
      for (final Conversation c in pinned) {
        rows.add(_RecentRow(state: state, conv: c, onOpen: onOpenChat));
      }
      // No second "recent chats" header: the row above the list already names
      // the section, so only the pinned group needs its own label.
      if (rest.isNotEmpty) rows.add(const SizedBox(height: 8));
    }
    for (final Conversation c in rest) {
      rows.add(_RecentRow(state: state, conv: c, onOpen: onOpenChat));
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: rows,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.text, required this.scheme});

  final String text;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2, left: 4, right: 4),
      child: Text(
        text,
        style: appText(
          size: 11.5,
          weight: FontWeight.w600,
          color: scheme.onSurface.withValues(alpha: 0.38),
        ),
      ),
    );
  }
}

class _RecentRow extends StatelessWidget {
  const _RecentRow({
    required this.state,
    required this.conv,
    required this.onOpen,
  });

  final AppState state;
  final Conversation conv;
  final void Function(Conversation conversation) onOpen;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String title = conv.title.isEmpty ? l.newChat : conv.title;
    final String? sub = conv.draft.trim().isNotEmpty
        ? '${l.draftPrefix}${conv.draft.trim()}'
        : null;

    return InkWell(
      onTap: () => onOpen(conv),
      onLongPress: () => _chatSheet(context, state, conv),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appText(
                      size: 14,
                      color: scheme.onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                  if (sub != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: appText(
                          size: 11.5,
                          color: scheme.onSurface.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              conv.pinned
                  ? Icons.push_pin_rounded
                  : Icons.chat_bubble_outline_rounded,
              size: 16,
              color: scheme.onSurface.withValues(
                alpha: conv.pinned ? 0.7 : 0.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Long-press on a chat: pin it to the top, rename it, or delete it.
Future<void> _chatSheet(
  BuildContext context,
  AppState state,
  Conversation conv,
) async {
  final L10n l = L10nScope.of(context);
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ListTile(
                  leading: Icon(
                    conv.pinned
                        ? Icons.push_pin_outlined
                        : Icons.push_pin_rounded,
                    color: scheme.onSurface,
                  ),
                  title: Text(
                    conv.pinned ? l.unpinChat : l.pinChat,
                    style: appText(color: scheme.onSurface),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    state.togglePin(conv);
                  },
                ),
                ListTile(
                  leading: Icon(
                    conv.archived
                        ? Icons.unarchive_outlined
                        : Icons.archive_outlined,
                    color: scheme.onSurface,
                  ),
                  title: Text(
                    conv.archived ? l.unarchiveChat : l.archiveChat,
                    style: appText(color: scheme.onSurface),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    state.toggleArchive(conv);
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
                    _renameChat(context, state, conv);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.delete_outline_rounded, color: scheme.error),
                  title: Text(
                    l.deleteChat,
                    style: appText(color: scheme.error),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    state.deleteConversation(conv.id);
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

Future<void> _renameChat(
  BuildContext context,
  AppState state,
  Conversation conv,
) async {
  final L10n l = L10nScope.of(context);
  final TextEditingController controller = TextEditingController(
    text: conv.title,
  );
  await showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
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
            state.saveConversation(conv);
            Navigator.of(dialogContext).pop();
          },
          child: Text(l.save),
        ),
      ],
    ),
  );
}
