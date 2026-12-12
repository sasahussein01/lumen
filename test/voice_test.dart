import 'package:flutter_test/flutter_test.dart';

import 'package:lumen/data/voice.dart';

void main() {
  test('what the voice says has no markdown furniture in it', () {
    const String reply = '''
## خطة سريعة
- **اقرأ** الصفحة [من هنا](https://example.com/x).
- شوف `الملف` ده.
```dart
void main() {}
```
> ملاحظة: متتأخرش.
''';
    final String spoken = Voice.speakable(reply);
    expect(spoken, isNot(contains('#')));
    expect(spoken, isNot(contains('**')));
    expect(spoken, isNot(contains('```')));
    expect(spoken, isNot(contains('http')));
    expect(spoken, isNot(contains('](')));
    expect(spoken, isNot(contains('`')));
    expect(spoken, contains('اقرأ'));
    expect(spoken, contains('الصفحة'));
    expect(spoken, contains('الملف'));
    expect(spoken, contains('متتأخرش'));
  });

  test('an empty reply says nothing rather than speaking blank', () {
    expect(Voice.speakable('   \n\n '), isEmpty);
    expect(Voice.speakable('```\ncode only\n```'), isEmpty);
  });
}
