import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/stats.dart';
import '../../state/app_state.dart';
import '../widgets/app_shell.dart';
import 'settings_page.dart';

/// What the app actually holds, counted from the conversations on the device.
/// A quiet page: one big figure, then the numbers that answer "how much have I
/// used this".
class StatsPage extends StatelessWidget {
  const StatsPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = accentColorOf(state.settings.accent, dark: dark);
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final LumenStats stats = LumenStats.of(state.conversations);

    return SettingsScaffold(
      title: l.statistics,
      accent: accent,
      children: <Widget>[
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                l.num(stats.messages),
                style: appSerif(size: 64, color: fg, height: 1.0),
              ),
              const SizedBox(height: 4),
              Text(l.statsMessages, style: appText(size: 15, color: dim)),
            ],
          ),
        ),
        const SizedBox(height: 22),
        AppGroup(
          children: <Widget>[
            AppRow(
              icon: Icons.forum_outlined,
              label: l.statsChats,
              value: l.num(stats.chats),
            ),
            AppRow(
              icon: Icons.short_text_rounded,
              label: l.statsWords,
              value: l.num(stats.words),
            ),
            AppRow(
              icon: Icons.push_pin_outlined,
              label: l.statsPinned,
              value: l.num(stats.pinned),
            ),
            AppRow(
              icon: Icons.event_available_outlined,
              label: l.statsDays,
              value: l.num(stats.daysActive),
            ),
            AppRow(
              icon: Icons.memory_rounded,
              label: l.statsTopModel,
              // Isolates keep a Latin model name and its count in one piece
              // inside an Arabic row.
              value: stats.topModel.isEmpty
                  ? l.statsNone
                  : '\u2066${stats.topModel} · ${l.num(stats.topModelCount)}\u2069',
            ),
            AppRow(
              icon: Icons.notes_rounded,
              label: l.statsLongest,
              // A bare number here does not say what it counts, so it says
              // messages out loud.
              value: stats.longestChat == 0
                  ? l.statsNone
                  : l.messagesCount(stats.longestChat),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Text(
            '${l.num(stats.characters)} حرف',
            style: appText(size: 13, color: dim),
          ),
        ),
      ],
    );
  }
}
