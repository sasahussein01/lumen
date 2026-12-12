import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/ai/ai_client.dart';
import 'package:lumen/ai/florate_client.dart';
import 'package:lumen/data/models.dart';

/// Live check against the real hosts, through the app's own client. Run by
/// hand: flutter test test/florate_live_test.dart
void main() {
  test('florate: token, then a streamed reply', () async {
    final FlorateClient client = FlorateClient();
    final StringBuffer out = StringBuffer();
    await for (final String piece in client.stream(
      provider: kFlorateProvider,
      messages: <AiMessage>[
        const AiMessage(role: 'user', text: 'قل مرحبا في سطر واحد'),
      ],
      systemPrompt: 'اتكلم بالمصري و باختصار.',
    )) {
      out.write(piece);
    }
    // ignore: avoid_print
    print('FLORATE_REPLY(${out.length}): ${out.toString()}');
    expect(out.toString().trim(), isNotEmpty);
  }, timeout: const Timeout(Duration(seconds: 180)));

  test('florate: a bad model name fails as an error, not a crash', () async {
    final FlorateClient client = FlorateClient();
    final ProviderConfig broken = ProviderConfig(
      id: 'florate',
      kind: 'florate',
      name: 'ChatBox',
      baseUrl: 'https://api.florate.io',
      model: 'model-that-does-not-exist',
    );
    Object? failure;
    try {
      await for (final String _
          in client.stream(
            provider: broken,
            messages: <AiMessage>[
              const AiMessage(role: 'user', text: 'hi'),
            ],
            systemPrompt: '',
          )) {
        // Anything that arrives is fine; the point is how a failure arrives.
      }
    } catch (e) {
      failure = e;
    }
    // ignore: avoid_print
    print('FLORATE_FAILURE: $failure');
    expect(failure, anyOf(isNull, isA<AiException>()));
  }, timeout: const Timeout(Duration(seconds: 180)));
}
