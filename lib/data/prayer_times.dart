import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';
import '../core/l10n.dart';

/// One of the five prayers, with the time it starts today.
class PrayerTime {
  PrayerTime(this.name, this.label, this.at);

  final String name; // fajr, dhuhr, asr, maghrib, isha
  final String label; // الفجر
  final DateTime at;
}

/// Cairo's prayer times, from the Egyptian General Authority's own calculation,
/// fetched once a day and kept on the phone so the app opens instantly and works
/// with no connection.
class PrayerTimes {
  PrayerTimes._();

  static final PrayerTimes instance = PrayerTimes._();

  static const String _cacheKey = 'lumen.prayers.cache';

  List<PrayerTime> _today = <PrayerTime>[];
  DateTime? _forDay;
  String? _error;
  bool _loading = false;

  List<PrayerTime> get today => _today;
  String? get error => _error;
  bool get loading => _loading;

  /// The clock the app reads. Fixed only by the screenshot test.
  DateTime? _debugNow;

  DateTime get now => _debugNow ?? DateTime.now();

  /// The next prayer from now, or tomorrow's fajr when the day is done.
  PrayerTime? get next {
    final DateTime now = this.now;
    for (final PrayerTime p in _today) {
      if (p.at.isAfter(now)) return p;
    }
    return null;
  }

  /// For the screenshot test: today's times without a network call, on a clock
  /// that does not move, so the frame is the same on every run.
  void debugSet(List<PrayerTime> times, {DateTime? clock}) {
    _today = times;
    _debugNow = clock;
    _forDay = DateTime(now.year, now.month, now.day);
  }

  void debugClear() {
    _today = <PrayerTime>[];
    _forDay = null;
    _debugNow = null;
  }

  static DateTime? _parse(String raw, DateTime day) {
    final List<String> parts = raw.split(':');
    if (parts.length < 2) return null;
    final int? h = int.tryParse(parts[0]);
    final int? m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return DateTime(day.year, day.month, day.day, h, m);
  }

  /// Loads today's times: from disk when they are already there, from the
  /// network otherwise. A failure keeps yesterday's cache and reports it rather
  /// than emptying the screen.
  Future<void> load() async {
    final DateTime now = this.now;
    final DateTime day = DateTime(now.year, now.month, now.day);
    if (_forDay == day && _today.isNotEmpty) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_cacheKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final Map<String, dynamic> cached =
            jsonDecode(raw) as Map<String, dynamic>;
        if (cached['day'] == day.toIso8601String().substring(0, 10)) {
          _today = _decode(cached['times'] as Map<String, dynamic>, day);
          _forDay = day;
          if (_today.isNotEmpty) return;
        }
      } catch (_) {}
    }
    await refresh();
  }

  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    try {
      final HttpClient client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 20);
      try {
        final DateTime now = DateTime.now();
        final String date =
            '${now.day.toString().padLeft(2, '0')}-'
            '${now.month.toString().padLeft(2, '0')}-${now.year}';
        final Uri uri = Uri.parse(
          'https://api.aladhan.com/v1/timings/$date'
          '?latitude=30.0444&longitude=31.2357&method=5',
        );
        final HttpClientRequest req = await client.getUrl(uri);
        final HttpClientResponse res = await req.close();
        final String body = await res.transform(utf8.decoder).join();
        if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
        final Map<String, dynamic> decoded =
            jsonDecode(body) as Map<String, dynamic>;
        final Map<String, dynamic> timings =
            (decoded['data'] as Map<String, dynamic>)['timings']
                as Map<String, dynamic>;
        final DateTime day = DateTime(now.year, now.month, now.day);
        _today = _decode(timings, day);
        _forDay = day;
        _error = null;
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          _cacheKey,
          jsonEncode(<String, dynamic>{
            'day': day.toIso8601String().substring(0, 10),
            'times': timings,
          }),
        );
      } finally {
        client.close(force: true);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
    }
  }

  static List<PrayerTime> _decode(Map<String, dynamic> timings, DateTime day) {
    const Map<String, String> labels = <String, String>{
      'Fajr': 'الفجر',
      'Dhuhr': 'الظهر',
      'Asr': 'العصر',
      'Maghrib': 'المغرب',
      'Isha': 'العشاء',
    };
    final List<PrayerTime> out = <PrayerTime>[];
    labels.forEach((String key, String label) {
      final Object? raw = timings[key];
      if (raw is! String) return;
      final DateTime? at = _parse(raw.split(' ').first, day);
      if (at == null) return;
      out.add(PrayerTime(key.toLowerCase(), label, at));
    });
    return out;
  }

  /// "٣ ساعات و ١٢ دقيقة" style gap, or the minutes when it is close.
  String untilText(DateTime at) {
    final Duration d = at.difference(now);
    if (d.isNegative) return 'دلوقتي';
    if (d.inMinutes < 60) return 'فاضل ${arabicDigits(d.inMinutes)} دقيقة';
    final int h = d.inHours;
    final int m = d.inMinutes % 60;
    return m == 0
        ? 'فاضل ${arabicDigits(h)} ساعة'
        : 'فاضل ${arabicDigits(h)} ساعة و ${arabicDigits(m)} دقيقة';
  }

  static String clock(DateTime at) {
    final int h12 = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final String m = at.minute.toString().padLeft(2, '0');
    final String suffix = at.hour < 12 ? 'ص' : 'م';
    return '\u2066${arabicDigits(h12)}:${arabicDigits(m)}\u2069 $suffix';
  }
}
