import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/ai/ai_client.dart';
import 'package:lumen/data/models.dart';
import 'package:lumen/data/repository.dart';

/// The frames below were captured from the live endpoint on his own key, so the
/// parser is tested against the real shape rather than a shape I assumed.
void main() {
  test('a streaming frame yields its words', () {
    const String frame =
        '{"candidates": [{"content": {"parts": [{"text": "ابدأ يومك بكوباية '
        'مية كبيرة واب"}],"role": "model"},"index": 0}],"usageMetadata": '
        '{"promptTokenCount": 29,"candidatesTokenCount": 11,"totalTokenCount": '
        '281}}';
    expect(
      AiHttpClientTestHook.geminiText(frame),
      'ابدأ يومك بكوباية مية كبيرة واب',
    );
  });

  test('a frame with no words is skipped, not thrown', () {
    expect(
      AiHttpClientTestHook.geminiText(
        '{"usageMetadata": {"totalTokenCount": 3}}',
      ),
      isNull,
    );
    expect(AiHttpClientTestHook.geminiText('not json'), isNull);
  });

  test('a cut-off answer is read from the provider, not guessed', () {
    // Gemini says MAX_TOKENS, the OpenAI-compatible endpoints say length.
    expect(
      HttpAiClient.finishReasonOf(
        '{"candidates":[{"content":{"parts":[{"text":"x"}]},"finishReason":"MAX_TOKENS"}]}',
        gemini: true,
      ),
      'MAX_TOKENS',
    );
    expect(
      HttpAiClient.finishReasonOf(
        '{"choices":[{"delta":{"content":"x"},"finish_reason":"length"}]}',
        gemini: false,
      ),
      'length',
    );
    // A finished answer carries no cut-off word, and a broken frame is null.
    expect(
      HttpAiClient.finishReasonOf(
        '{"candidates":[{"finishReason":"STOP"}]}',
        gemini: true,
      ),
      'STOP',
    );
    expect(HttpAiClient.finishReasonOf('not json', gemini: false), isNull);
  });

  test('the gemini provider is first when the build carries a key', () {
    final List<ProviderConfig> list = RepositoryTestHook.defaultProviders();
    if (kGeminiKey.isEmpty) {
      expect(list.any((ProviderConfig p) => p.isGemini), isFalse);
    } else {
      expect(list.first.isGemini, isTrue);
      expect(list.first.apiKey, isNotEmpty);
    }
  });
}
