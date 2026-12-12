import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'chat_page.dart';
import 'settings/settings_page.dart';

/// The messages he starred, newest first, each with the chat it came from so a
/// saved answer can be found again months later.
class StarredPage extends StatelessWidget {
  const StarredPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = accentColorOf(state.settings.accent, dark: dark);
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color fg = dark ? Palette.text : Palette.textLight;

    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        final List<({Conversation chat, ChatMessage message})> saved =
            state.starredMessages;
        return SettingsScaffold(
          title: l.starredTitle,
          accent: accent,
          children: <Widget>[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
              child: Text(
                saved.isEmpty ? l.starredEmpty : l.starredNote,
                style: appText(size: 13, color: dim),
              ),
            ),
            for (final ({Conversation chat, ChatMessage message}) item in saved)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                child: Material(
                  color: dark ? Palette.surface : Palette.surfaceLight,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => ChatPage(
                          state: state,
                          conversationId: item.chat.id,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  item.chat.title.isEmpty
                                      ? l.newChat
                                      : item.chat.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: appText(
                                    size: 12,
                                    weight: FontWeight.w600,
                                    color: dim,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => state.toggleStar(
                                  item.chat,
                                  item.message.id,
                                ),
                                child: Icon(
                                  Icons.star_rounded,
                                  size: 18,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.message.text.trim(),
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: appText(
                              size: 14.5,
                              color: fg,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
