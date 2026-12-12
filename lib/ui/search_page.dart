import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'chat_page.dart';
import 'widgets/app_shell.dart';
import 'widgets/lumen_motion.dart';

/// One hit from the in-app search: either a chat whose title matched, or one
/// message inside a chat.
class _Hit {
  _Hit({
    required this.conversation,
    required this.title,
    required this.snippet,
    this.messageId,
  });

  final Conversation conversation;
  final String title;
  final String snippet;
  final String? messageId;
}

/// Search across every chat and every message, opened from the chat header.
/// Typing filters as it goes; tapping a result opens that chat with the match
/// marked, so nothing has to be scrolled through by hand.
/// Message text as it should read in a search row: markdown markers and code
/// fences stripped, so the excerpt looks like writing rather than source.
String plainSnippet(String text) {
  return text
      .replaceAll(RegExp(r'```[\s\S]*?```'), ' ')
      .replaceAllMapped(
        RegExp(r'\[([^\]]+)\]\([^)]+\)'),
        (Match m) => m.group(1) ?? '',
      )
      .replaceAll(RegExp(r'[#*_>`~]+'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

class ChatSearchPage extends StatefulWidget {
  const ChatSearchPage({super.key, required this.state});

  final AppState state;

  @override
  State<ChatSearchPage> createState() => _ChatSearchPageState();
}

class _ChatSearchPageState extends State<ChatSearchPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Color get _accent => accentColorOf(
    widget.state.settings.accent,
    dark: Theme.of(context).brightness == Brightness.dark,
  );

  List<_Hit> get _hits {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) return const <_Hit>[];
    final List<_Hit> chats = <_Hit>[];
    final List<_Hit> messages = <_Hit>[];
    for (final Conversation c in widget.state.conversations) {
      if (c.title.toLowerCase().contains(q)) {
        final ChatMessage? last = c.lastMessage;
        chats.add(
          _Hit(
            conversation: c,
            title: c.title.isEmpty ? 'محادثة' : c.title,
            snippet: plainSnippet(last?.text ?? ''),
          ),
        );
      }
      for (final ChatMessage m in c.messages) {
        if (m.text.toLowerCase().contains(q)) {
          messages.add(
            _Hit(
              conversation: c,
              title: c.title.isEmpty ? 'محادثة' : c.title,
              snippet: plainSnippet(m.text),
              messageId: m.id,
            ),
          );
        }
        if (messages.length >= 40) break;
      }
    }
    return <_Hit>[...chats.take(8), ...messages];
  }

  void _open(_Hit hit) {
    HapticFeedback.selectionClick();
    Navigator.of(context).pushReplacement(
      GlassPageRoute(
        builder: (BuildContext context) => ChatPage(
          state: widget.state,
          conversationId: hit.conversation.id,
          highlight: _query.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final L10n l = L10nScope.of(context);
    final List<_Hit> hits = _hits;
    final int chatCount = hits.where((_Hit h) => h.messageId == null).length;

    return AppScaffold(
      title: Text(l.searchChats, maxLines: 1, overflow: TextOverflow.ellipsis),
      leading: AppIconButton(
        icon: Icons.arrow_back_rounded,
        onPressed: () => Navigator.of(context).maybePop(),
        semanticLabel: l.cancel,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
            child: Container(
              decoration: BoxDecoration(
                color: scheme.onSurface.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: scheme.onSurface.withValues(alpha: 0.08),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: scheme.onSurface.withValues(alpha: 0.4),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _focus,
                      style: appText(size: 15, color: scheme.onSurface),
                      cursorColor: _accent,
                      textInputAction: TextInputAction.search,
                      onChanged: (String v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 15,
                        ),
                        hintText: l.searchHint,
                        hintStyle: appText(
                          size: 14.5,
                          color: scheme.onSurface.withValues(alpha: 0.38),
                        ),
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _controller.clear();
                        setState(() => _query = '');
                      },
                      child: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: scheme.onSurface.withValues(alpha: 0.45),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: hits.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (_query.trim().isNotEmpty) ...<Widget>[
                            LumenMotion(
                              'empty_search',
                              color: HomeColors.of(
                                Theme.of(context).brightness,
                              ).signal,
                              width: 48,
                              height: 46,
                              fallback: Icon(
                                Icons.search_off_rounded,
                                size: 36,
                                color: HomeColors.of(
                                  Theme.of(context).brightness,
                                ).signal,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Text(
                            _query.trim().isEmpty
                                ? l.searchHint
                                : l.searchNothing,
                            textAlign: TextAlign.center,
                            style: appText(
                              size: 14,
                              color: scheme.onSurface.withValues(alpha: 0.42),
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 24),
                    itemCount: hits.length + (chatCount > 0 ? 1 : 0),
                    itemBuilder: (BuildContext context, int index) {
                      if (chatCount > 0 && index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 8),
                          child: Text(
                            l.searchInChats,
                            style: appText(
                              size: 11,
                              color: scheme.onSurface.withValues(alpha: 0.38),
                              weight: FontWeight.w600,
                              letterSpacing: 1,
                            ),
                          ),
                        );
                      }
                      final int i = chatCount > 0 ? index - 1 : index;
                      final _Hit hit = hits[i];
                      final bool startsMessages =
                          chatCount > 0 && i == chatCount;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (startsMessages)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 14,
                                bottom: 8,
                              ),
                              child: Text(
                                l.searchInMessages,
                                style: appText(
                                  size: 11,
                                  color: scheme.onSurface.withValues(
                                    alpha: 0.38,
                                  ),
                                  weight: FontWeight.w600,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          _HitRow(
                            hit: hit,
                            query: _query.trim(),
                            accent: _accent,
                            onTap: () => _open(hit),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomBar: null,
    );
  }
}

class _HitRow extends StatelessWidget {
  const _HitRow({
    required this.hit,
    required this.query,
    required this.accent,
    required this.onTap,
  });

  final _Hit hit;
  final String query;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final L10n l = L10nScope.of(context);
    final bool isMessage = hit.messageId != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  isMessage
                      ? Icons.chat_bubble_outline_rounded
                      : Icons.forum_outlined,
                  size: 15,
                  color: scheme.onSurface.withValues(alpha: 0.35),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      hit.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(
                        size: 14,
                        color: scheme.onSurface,
                        weight: FontWeight.w600,
                      ),
                    ),
                    if (hit.snippet.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: _Snippet(
                          text: hit.snippet,
                          query: query,
                          accent: accent,
                        ),
                      ),
                    if (isMessage)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          l.searchJump,
                          style: appText(
                            size: 11,
                            color: accent.withValues(alpha: 0.9),
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The message excerpt with the matched word picked out in the accent colour,
/// so the eye lands on why this row is here.
class _Snippet extends StatelessWidget {
  const _Snippet({
    required this.text,
    required this.query,
    required this.accent,
  });

  final String text;
  final String query;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextStyle base = appText(
      size: 13,
      color: scheme.onSurface.withValues(alpha: 0.55),
      height: 1.45,
    );
    final String hay = text.toLowerCase();
    final String needle = query.toLowerCase();
    final int at = needle.isEmpty ? -1 : hay.indexOf(needle);
    if (at < 0) {
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: base,
      );
    }
    final int from = at - 40 < 0 ? 0 : at - 40;
    final int to = at + needle.length + 70 > text.length
        ? text.length
        : at + needle.length + 70;
    final String before = text.substring(from, at);
    final String match = text.substring(at, at + needle.length);
    final String after = text.substring(at + needle.length, to);
    return Text.rich(
      TextSpan(
        style: base,
        children: <InlineSpan>[
          TextSpan(text: from > 0 ? '…$before' : before),
          TextSpan(
            text: match,
            style: base.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
              backgroundColor: accent.withValues(alpha: 0.12),
            ),
          ),
          TextSpan(text: after),
        ],
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}
