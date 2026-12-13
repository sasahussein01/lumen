import 'package:flutter_test/flutter_test.dart';

import 'package:lumen/data/prayer_alerts.dart';
import 'package:lumen/data/reminders.dart';

Map<String, Map<String, String>> _month(List<String> days) {
  final Map<String, Map<String, String>> out = <String, Map<String, String>>{};
  for (final String day in days) {
    out[day] = <String, String>{
      'Fajr': '05:12 (EET)',
      'Dhuhr': '11:52 (EET)',
      'Asr': '14:52 (EET)',
      'Maghrib': '17:02 (EET)',
      'Isha': '18:32 (EET)',
    };
  }
  return out;
}

void main() {
  test('only the prayers still to come today are scheduled', () {
    final List<PrayerAlarm> plan = PrayerAlerts.plan(
      _month(<String>['2026-12-13']),
      DateTime(2026, 12, 13, 15, 30),
    );
    expect(plan.map((PrayerAlarm a) => a.label), <String>['المغرب', 'العشاء']);
    expect(plan.first.at, DateTime(2026, 12, 13, 17, 2));
    expect(plan.first.body, contains('القاهرة'));
  });

  test('a week ahead is planned and no further', () {
    final List<String> days = <String>[
      for (int d = 13; d <= 25; d++) '2026-12-${d.toString().padLeft(2, '0')}',
    ];
    final List<PrayerAlarm> plan = PrayerAlerts.plan(
      _month(days),
      DateTime(2026, 12, 13, 0, 30),
    );
    // Seven days, five prayers each, all still ahead.
    expect(plan.length, PrayerAlerts.daysAhead * 5);
    expect(plan.first.at.day, 13);
    expect(plan.last.at.day, 19);
  });

  test('a day the source did not send is skipped, not guessed', () {
    final List<PrayerAlarm> plan = PrayerAlerts.plan(
      _month(<String>['2026-12-13', '2026-12-15']),
      DateTime(2026, 12, 13, 1, 0),
    );
    expect(plan.where((PrayerAlarm a) => a.at.day == 14), isEmpty);
    expect(plan.where((PrayerAlarm a) => a.at.day == 15).length, 5);
  });

  test(
    'a broken clock string is dropped rather than scheduled at midnight',
    () {
      final List<PrayerAlarm> plan = PrayerAlerts.plan(
        <String, Map<String, String>>{
          '2026-12-13': <String, String>{'Fajr': 'nonsense', 'Dhuhr': '11:52'},
        },
        DateTime(2026, 12, 13, 1, 0),
      );
      expect(plan.length, 1);
      expect(plan.first.label, 'الظهر');
    },
  );
}
