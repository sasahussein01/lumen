import 'models.dart';

/// Real numbers, counted from what is on the device. Nothing here is invented
/// for display: every figure comes from the conversations the app already
/// stores, so it moves the moment he writes.
class LumenStats {
  const LumenStats({
    required this.chats,
    required this.messages,
    required this.words,
    required this.characters,
    required this.pinned,
    required this.drafts,
    required this.daysActive,
    required this.longestChat,
    required this.longestChatTitle,
    required this.topModel,
    required this.topModelCount,
    required this.lastAt,
  });

  final int chats;
  final int messages;
  final int words;
  final int characters;
  final int pinned;
  final int drafts;
  final int daysActive;
  final int longestChat;
  final String longestChatTitle;
  final String topModel;
  final int topModelCount;
  final DateTime? lastAt;

  static const LumenStats empty = LumenStats(
    chats: 0,
    messages: 0,
    words: 0,
    characters: 0,
    pinned: 0,
    drafts: 0,
    daysActive: 0,
    longestChat: 0,
    longestChatTitle: '',
    topModel: '',
    topModelCount: 0,
    lastAt: null,
  );

  static LumenStats of(List<Conversation> conversations) {
    if (conversations.isEmpty) return empty;
    int messages = 0;
    int characters = 0;
    int pinned = 0;
    int drafts = 0;
    int longest = 0;
    String longestTitle = '';
    final Map<String, int> models = <String, int>{};
    final Set<String> days = <String>{};
    DateTime? last;

    for (final Conversation c in conversations) {
      if (c.pinned) pinned++;
      if (c.draft.trim().isNotEmpty) drafts++;
      if (c.messages.length > longest) {
        longest = c.messages.length;
        longestTitle = c.title;
      }
      // A chat with no model recorded says nothing about which model he uses,
      // so it is left out rather than counted as a dash.
      if (c.model.isNotEmpty) {
        models[c.model] = (models[c.model] ?? 0) + 1;
      }
      for (final ChatMessage m in c.messages) {
        messages++;
        characters += m.text.trim().length;
        final DateTime at = m.createdAt;
        days.add('${at.year}-${at.month}-${at.day}');
        if (last == null || at.isAfter(last)) last = at;
      }
    }

    int topCount = 0;
    String top = '';
    models.forEach((String model, int count) {
      if (count > topCount) {
        topCount = count;
        top = model;
      }
    });

    return LumenStats(
      chats: conversations.length,
      messages: messages,
      // Arabic counts words by whitespace the same way English does.
      words: conversations
          .expand((Conversation c) => c.messages)
          .map((ChatMessage m) => m.text.trim())
          .where((String t) => t.isNotEmpty)
          .fold<int>(
            0,
            (int sum, String t) =>
                sum + t.split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).length,
          ),
      characters: characters,
      pinned: pinned,
      drafts: drafts,
      daysActive: days.length,
      longestChat: longest,
      longestChatTitle: longestTitle,
      topModel: top,
      topModelCount: topCount,
      lastAt: last,
    );
  }
}
