import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lumen/data/app_lock.dart';
import 'package:lumen/data/models.dart';
import 'package:lumen/data/stats.dart';

/// The counts and the lock: no rendering, just the numbers the screens show
/// and the promise that a PIN is never stored in the clear.
void main() {
  test('stats are counted from the conversations, not invented', () {
    final Conversation a = Conversation(
      title: 'a',
      model: 'qwen7b',
      pinned: true,
      draft: 'نص',
      messages: <ChatMessage>[
        ChatMessage(role: Role.user, text: 'واحد اتنين تلاتة'),
        ChatMessage(role: Role.assistant, text: 'أربعة'),
      ],
    );
    final Conversation b = Conversation(
      title: 'b',
      model: 'qwen7b',
      messages: <ChatMessage>[ChatMessage(role: Role.user, text: 'خمسة')],
    );
    final LumenStats stats = LumenStats.of(<Conversation>[a, b]);
    expect(stats.chats, 2);
    expect(stats.messages, 3);
    expect(stats.words, 5);
    expect(stats.pinned, 1);
    expect(stats.drafts, 1);
    expect(stats.longestChat, 2);
    expect(stats.topModel, 'qwen7b');
    expect(stats.topModelCount, 2);
    expect(LumenStats.of(<Conversation>[]).messages, 0);
  });

  test('a draft survives a round trip through storage', () {
    final Conversation c = Conversation(title: 'x', draft: 'كلام مش مبعوت');
    final Conversation back = Conversation.fromJson(c.toJson());
    expect(back.draft, 'كلام مش مبعوت');
  });

  test('the lock keeps only a hash and checks the right pin', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppLock lock = await AppLock.load();
    expect(lock.enabled, isFalse);
    await lock.setPin('4821');
    expect(lock.enabled, isTrue);
    expect(lock.check('4821'), isTrue);
    expect(lock.check('0000'), isFalse);
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('lumen.lock.hash'), isNot(contains('4821')));
    await lock.disable();
    expect(lock.enabled, isFalse);
  });
}
