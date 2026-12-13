import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import 'reminders.dart';

/// The adhan: the five prayer times, ringing with the app closed.
///
/// A month of times is fetched once from the same source the home card uses,
/// kept on the phone, and the next days are handed to the reminder channel. It
/// is a switch he owns: off means every one of them is cancelled.
class PrayerAlerts {
  PrayerAlerts._();

  static final PrayerAlerts instance = PrayerAlerts._();

  static const String _flagKey = 'lumen.prayers.alerts';
  static const String _monthKey = 'lumen.prayers.month';
  static const String _monthDayKey = 'lumen.prayers.month.day';

  /// How many days ahead are scheduled at once. A week covers a holiday and
  /// still leaves a short list of pending notifications on the phone.
  static const int daysAhead = 7;

  static const Map<String, String> labels = <String, String>{
    'Fajr': 'الفجر',
    'Dhuhr': 'الظهر',
    'Asr': 'العصر',
    'Maghrib': 'المغرب',
    'Isha': 'العشاء',
  };

  Future<bool> enabled() async {
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      return p.getBool(_flagKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Turning it on fetches and schedules straight away; turning it off clears
  /// every prayer alert from the phone.
  Future<void> setEnabled(bool on) async {
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      await p.setBool(_flagKey, on);
    } catch (_) {}
    if (on) {
      await sync();
    } else {
      await ReminderService.instance.cancelPrayers();
    }
  }

  /// Makes sure the days ahead are scheduled. Called when the app opens, so a
  /// phone that has been asleep for a week catches up on its own.
  Future<void> sync() async {
    if (!await enabled()) return;
    final Map<String, Map<String, String>> month = await _month();
    if (month.isEmpty) return;
    final List<PrayerAlarm> planned = plan(month, DateTime.now());
    // One call per day, so a day that has no times left simply clears.
    final Map<int, List<PrayerAlarm>> byDay = <int, List<PrayerAlarm>>{};
    for (final PrayerAlarm alarm in planned) {
      byDay.putIfAbsent(alarm.at.day, () => <PrayerAlarm>[]).add(alarm);
    }
    final DateTime now = DateTime.now();
    for (int i = 0; i < daysAhead; i++) {
      final DateTime day = now.add(Duration(days: i));
      final List<PrayerAlarm> alarms = byDay[day.day] ?? const <PrayerAlarm>[];
      await ReminderService.instance.schedulePrayers(day.day, alarms);
    }
  }

  /// What should be scheduled between now and a week out. Pure, so the whole
  /// rule can be checked without a phone or a notification plugin.
  static List<PrayerAlarm> plan(
    Map<String, Map<String, String>> month,
    DateTime now,
  ) {
    final List<PrayerAlarm> out = <PrayerAlarm>[];
    final DateTime today = DateTime(now.year, now.month, now.day);
    for (int i = 0; i < daysAhead; i++) {
      final DateTime day = today.add(Duration(days: i));
      final String key =
          '${day.year.toString().padLeft(4, '0')}-'
          '${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}';
      final Map<String, String>? timings = month[key];
      if (timings == null) continue;
      for (final MapEntry<String, String> e in labels.entries) {
        final String? raw = timings[e.key];
        if (raw == null) continue;
        final DateTime? at = _at(raw, day);
        if (at == null || !at.isAfter(now)) continue;
        out.add(
          PrayerAlarm(
            label: e.value,
            body: 'حان وقت الصلاة في القاهرة.',
            at: at,
          ),
        );
      }
    }
    return out;
  }

  static DateTime? _at(String raw, DateTime day) {
    // The API answers like "05:12" or "05:12 (EET)".
    final String clock = raw.trim().split(' ').first;
    final List<String> parts = clock.split(':');
    if (parts.length < 2) return null;
    final int? h = int.tryParse(parts[0]);
    final int? m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return DateTime(day.year, day.month, day.day, h, m);
  }

  /// A month of timings, keyed by yyyy-mm-dd. Cached per month, so the switch
  /// and the app's own opening do not refetch the same month.
  Future<Map<String, Map<String, String>>> _month() async {
    final DateTime now = DateTime.now();
    final String stamp = '${now.year}-${now.month}';
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      if (p.getString(_monthDayKey) == stamp) {
        final String? raw = p.getString(_monthKey);
        if (raw != null && raw.isNotEmpty) return _decode(raw);
      }
    } catch (_) {}
    final Map<String, Map<String, String>> fetched = await _fetch(
      now.year,
      now.month,
    );
    if (fetched.isNotEmpty) {
      try {
        final SharedPreferences p = await SharedPreferences.getInstance();
        await p.setString(_monthKey, jsonEncode(fetched));
        await p.setString(_monthDayKey, stamp);
      } catch (_) {}
    }
    return fetched;
  }

  Future<Map<String, Map<String, String>>> _fetch(int year, int month) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final Uri uri = Uri.parse(
        'https://api.aladhan.com/v1/calendar/$year/$month'
        '?latitude=30.0444&longitude=31.2357&method=5',
      );
      final HttpClientRequest req = await client.getUrl(uri);
      final HttpClientResponse res = await req.close();
      final String body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) return <String, Map<String, String>>{};
      return _decode(body);
    } catch (_) {
      return <String, Map<String, String>>{};
    } finally {
      client.close(force: true);
    }
  }

  static Map<String, Map<String, String>> _decode(String raw) {
    final Map<String, Map<String, String>> out =
        <String, Map<String, String>>{};
    try {
      final Map<String, dynamic> root = jsonDecode(raw) as Map<String, dynamic>;
      final Object? data = root['data'];
      if (data is! List) return out;
      for (final Object? day in data) {
        if (day is! Map) continue;
        final Object? timings = day['timings'];
        final Object? date = day['date'];
        if (timings is! Map || date is! Map) continue;
        final Object? greg = date['gregorian'];
        if (greg is! Map) continue;
        final Object? dd = greg['date'];
        if (dd is! String) continue;
        final List<String> parts = dd.split('-');
        if (parts.length != 3) continue;
        final String key = '${parts[2]}-${parts[1]}-${parts[0]}';
        final Map<String, String> times = <String, String>{};
        for (final String name in labels.keys) {
          final Object? value = timings[name];
          if (value is String) times[name] = value;
        }
        if (times.isNotEmpty) out[key] = times;
      }
    } catch (_) {}
    return out;
  }
}
