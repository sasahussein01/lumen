import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/data/api_keys.dart';

void main() {
  test('a key is only ever shown by its last four characters', () {
    const ApiKeyEntry e = ApiKeyEntry(
      host: 'aistudio.google.com',
      label: 'Gemini',
      key: 'AIzaSyB1234567890abcdefghijklmnopqrstu',
    );
    expect(e.masked, '••••rstu');
    expect(e.masked.contains('AIza'), isFalse);
  });

  test('a short key gives nothing away at all', () {
    const ApiKeyEntry e = ApiKeyEntry(host: 'x.test', label: '', key: 'ab');
    expect(e.masked, '••••');
  });

  test('only a Gemini shaped key offers to be plugged into the app', () {
    expect(
      const ApiKeyEntry(
        host: 'aistudio.google.com',
        label: '',
        key: 'abc',
      ).looksLikeGemini,
      isTrue,
    );
    expect(
      const ApiKeyEntry(
        host: 'example.com',
        label: '',
        key: 'AIza1234567890abcdefghijklmnopqrstuvw',
      ).looksLikeGemini,
      isTrue,
    );
    expect(
      const ApiKeyEntry(
        host: 'example.com',
        label: '',
        key: 'sk-abcdefghijklmnopqrstuvwxyz',
      ).looksLikeGemini,
      isFalse,
    );
  });
}
