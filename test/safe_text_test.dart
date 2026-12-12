import 'package:flutter_test/flutter_test.dart';

import 'package:lumen/core/safe_text.dart';

void main() {
  test('a failure shown to him never carries source code', () {
    const String raw = 'Exception: failed\n```python\nimport random\n'
        'def guess():\n    print("x")\n```\nSocketException: closed';
    final String shown = humanError(raw);
    expect(shown, isNot(contains('def guess')));
    expect(shown, isNot(contains('```')));
    expect(shown, contains('Exception'));
    expect(shown.length, lessThanOrEqualTo(181));
  });

  test('source is recognised so a panel can refuse to print it', () {
    const String game = 'import random\n\ndef play():\n'
        '    number = random.randint(1, 10)\n    while True:\n'
        '        print(number)\n';
    expect(looksLikeCode(game), isTrue);
    expect(looksLikeCode('تم: هفكّرك الأحد الساعة 9 الصبح.'), isFalse);
    expect(looksLikeCode(''), isFalse);
  });

  test('an empty failure still says something a person can read', () {
    expect(humanError('   '), isNotEmpty);
    expect(humanError('```\nonly code\n```'), isNotEmpty);
  });
}
