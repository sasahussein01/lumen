import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';

/// Where a forwarded message lands. Drawn with the same chrome as the "+"
/// sheet: the same cream, the same handle, the same close button, and the
/// chats as rounded rows with their own icon and a chevron.
class ForwardSheet extends StatelessWidget {
  const ForwardSheet({
    super.key,
    required this.chats,
    required this.onPick,
    required this.onNewChat,
  });

  final List<Conversation> chats;
  final ValueChanged<Conversation> onPick;
  final VoidCallback onNewChat;

  static Future<void> show(
    BuildContext context, {
    required List<Conversation> chats,
    required ValueChanged<Conversation> onPick,
    required VoidCallback onNewChat,
  }) {
    // Reduce Motion: open with no slide when the platform asks for less motion.
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: reduce ? AnimationStyle.noAnimation : null,
      builder: (BuildContext context) => ForwardSheet(
        chats: chats,
        onPick: onPick,
        onNewChat: onNewChat,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color card = dark ? Palette.surface : Palette.surfaceLight;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    final bool rtl = Directionality.of(context) == TextDirection.rtl;

    Widget row({
      required IconData icon,
      required String label,
      required VoidCallback tap,
      String? sub,
      bool highlight = false,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: card,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              tap();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(alpha: highlight ? 0.16 : 0.10),
                    ),
                    child: Icon(icon, size: 19, color: accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: appText(
                            size: 15,
                            weight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                        if (sub != null && sub.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              sub,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: appText(size: 12.5, color: dim),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    rtl
                        ? Icons.chevron_right_rounded
                        : Icons.chevron_left_rounded,
                    size: 20,
                    color: dim,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // A Material ancestor, or every Text in here falls back to Flutter's red
    // on yellow debug style.
    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: appText(size: 15, color: ink),
        child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: dim.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l.pickChat,
                        style: appSerif(size: 19, color: ink),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dim.withValues(alpha: 0.12),
                        ),
                        child: Icon(Icons.close_rounded, size: 18, color: ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                row(
                  icon: Icons.add_comment_outlined,
                  label: l.newChat,
                  highlight: true,
                  tap: () {
                    Navigator.of(context).pop();
                    onNewChat();
                  },
                ),
                for (final Conversation c in chats)
                  row(
                    icon: Icons.forum_outlined,
                    label: c.title.isEmpty ? l.newChat : c.title,
                    sub: _lastLine(c),
                    tap: () {
                      Navigator.of(context).pop();
                      onPick(c);
                    },
                  ),
              ],
            ),
            ),
          ),
        ),
        ),
      ),
    );
  }

  /// One dim line under a chat's name, so two chats with similar titles are
  /// told apart at a glance.
  static String _lastLine(Conversation c) {
    final ChatMessage? last = c.lastMessage;
    if (last == null) return '';
    final String text = last.text.trim().replaceAll('\n', ' ');
    if (text.isEmpty) return '';
    return text.length <= 44 ? text : '${text.substring(0, 44)}…';
  }
}
