import 'package:flutter_test/flutter_test.dart';
import 'package:lumen/ui/widgets/steps.dart';

/// Every tool the model can call needs a line a person reads, in his language.
/// A tool that slips through shows up as "web click" in an Arabic chat, which
/// is exactly the kind of detail that makes an app feel foreign.
void main() {
  const List<String> tools = <String>[
    'web_find',
    'web_open',
    'web_map',
    'web_click',
    'web_type',
    'web_submit',
    'web_scroll',
    'web_back',
    'web_signup',
    'web_fill_password',
    'web_capture_key',
    'reminder_set',
    'reminder_list',
    'reminder_cancel',
    'voice_note',
  ];

  test('every browser and phone tool has an Arabic label', () {
    for (final String tool in tools) {
      final String label = stepLabel(tool);
      expect(label, isNot(tool), reason: '$tool has no label');
      expect(
        RegExp(r'[a-z_]').hasMatch(label),
        isFalse,
        reason: '$tool still shows latin letters: $label',
      );
    }
  });

  test('an unknown browser tool still reads as Arabic, not as a tool name', () {
    expect(stepLabel('web_something_new'), 'اشتغل على الصفحة');
  });
}
