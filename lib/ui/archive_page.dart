import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'chat_page.dart';
import 'settings/settings_page.dart';
import 'widgets/app_shell.dart';

/// The chats he put away: still here, still openable, out of the list.
class ArchivePage extends StatelessWidget {
  const ArchivePage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = accentColorOf(state.settings.accent, dark: dark);
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;

    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        final List<Conversation> chats = state.archivedConversations;
        return SettingsScaffold(
          title: l.archiveTitle,
          accent: accent,
          children: <Widget>[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
              child: Text(
                chats.isEmpty ? l.archiveEmpty : l.archivedNote,
                style: appText(size: 13, color: dim),
              ),
            ),
            if (chats.isNotEmpty)
              AppGroup(
                children: <Widget>[
                  for (final Conversation c in chats)
                    AppRow(
                      icon: Icons.archive_outlined,
                      label: c.title.isEmpty ? l.newChat : c.title,
                      value: '${c.messages.length}',
                      showChevron: true,
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) => ChatPage(
                            state: state,
                            conversationId: c.id,
                          ),
                        ),
                      ),
                      trailing: IconButton(
                        onPressed: () => state.toggleArchive(c),
                        icon: Icon(
                          Icons.unarchive_outlined,
                          size: 18,
                          color: dim,
                        ),
                        tooltip: l.unarchiveChat,
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
