import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/ai/ai_client.dart';
import 'package:lumen/data/models.dart';

/// One real round trip through the same client the app uses, against the
/// keyless endpoint. Not a mock: this is the path a typed message takes.
void main() {
  test('live free-ai round trip', () async {
    final HttpAiClient client = HttpAiClient();
    final StringBuffer buf = StringBuffer();
    await for (final String piece in client.stream(
      provider: kFreeAiProvider,
      messages: const <AiMessage>[
        AiMessage(role: 'user', text: 'اكتب سطر واحد بس فيه كلمة تم'),
      ],
      temperature: 0.7,
      maxTokens: 512,
    )) {
      buf.write(piece);
    }
    final String reply = buf.toString().trim();
    // ignore: avoid_print
    print('LIVE_REPLY(${reply.length}): $reply');
    expect(reply, isNotEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
