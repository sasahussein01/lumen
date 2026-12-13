import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lumen/data/reminders.dart';
import 'package:lumen/data/repository.dart';
import 'package:lumen/data/tool_protocol.dart';
import 'package:lumen/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the model is told the clock and the zone, with no account linked', () {
    final String text = ToolProtocol.instructions(
      gmail: false,
      github: false,
      language: 'العربية',
      now: DateTime(2026, 12, 12, 19, 40),
      zoneName: ReminderService.zoneName,
    );
    expect(text, contains('2026-12-12T19:40'));
    expect(text, contains('Saturday'));
    expect(text, contains('Africa/Cairo'));
    expect(text, contains('reminder_set'));
    expect(text, contains('reminder_list'));
    expect(text, contains('reminder_cancel'));
  });

  test('a Cairo wall time is described the way he would say it', () {
    expect(
      ReminderService.describe(DateTime(2026, 12, 13, 9, 0)),
      'الأحد ١٣ ديسمبر، الساعة ٩:٠٠ الصبح',
    );
    expect(
      ReminderService.describe(DateTime(2026, 12, 13, 21, 5)),
      'الأحد ١٣ ديسمبر، الساعة ٩:٠٥ بالليل',
    );
    expect(
      ReminderService.describe(DateTime(2026, 12, 13, 9, 0), arabic: false),
      '2026-12-13 9:00 الصبح',
    );
  });

  test('a reminder chases him on its own, twice, then checks in', () {
    expect(ReminderService.followUpMinutes, <int>[12, 30, 60]);
    expect(
      ReminderService.followUpBodies.length,
      ReminderService.followUpMinutes.length,
    );
    // Follow-up ids never collide with a reminder id or with each other.
    expect(ReminderService.followUpId(1, 0), 11);
    expect(ReminderService.followUpId(1, 2), 13);
    expect(ReminderService.followUpId(2, 0), 21);
    final Set<int> ids = <int>{
      for (int r = 1; r <= 5; r++) ...<int>[
        r,
        for (int i = 0; i < ReminderService.followUpMinutes.length; i++)
          ReminderService.followUpId(r, i),
      ],
    };
    expect(ids.length, 5 * (1 + ReminderService.followUpMinutes.length));
  });

  test('a reminder without a usable time fails loudly', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = AppState(Repository());
    final String bad = await state.runTool(
      'reminder_set',
      <String, dynamic>{'when': 'بكرة الصبح', 'message': 'اتصل بأمك'},
    );
    expect(bad, startsWith('فشل'));
    expect(bad, contains('YYYY-MM-DDTHH:MM'));

    final String noMessage = await state.runTool(
      'reminder_set',
      <String, dynamic>{'when': '2026-12-13T09:00'},
    );
    expect(noMessage, startsWith('فشل'));
  });

  test('the model is told it can send a voice note', () {
    final String text = ToolProtocol.instructions(
      gmail: false,
      github: false,
      language: 'العربية',
      now: DateTime(2026, 12, 12, 19, 40),
    );
    expect(text, contains('voice_note'));
    expect(text, contains('text (required'));
  });

  test('a voice note with no words fails instead of recording silence', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = AppState(Repository());
    final String empty = await state.runTool(
      'voice_note',
      <String, dynamic>{'text': '   '},
    );
    expect(empty, startsWith('فشل'));
  });

  test('an empty reminder list says so instead of inventing one', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = AppState(Repository());
    final String empty = await state.runTool(
      'reminder_list',
      <String, dynamic>{},
    );
    expect(empty, contains('مفيش تذكيرات'));
  });
}
