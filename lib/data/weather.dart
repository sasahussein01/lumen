import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// Cairo's weather, from open-meteo, which needs no account and no key. Cached
/// for half an hour so opening the app does not hit the network every time,
/// and quiet when it cannot reach it: the greeting simply loses its line.
class Weather {
  Weather._();

  static final Weather instance = Weather._();

  static const String _cacheKey = 'lumen.weather';

  int? tempC;
  int? code;

  /// Test-only stand-in, so a frame does not need the network.
  void debugSet({int? temp, int? weatherCode}) {
    tempC = temp;
    code = weatherCode;
  }

  bool get hasData => tempC != null;

  /// One short Arabic phrase for the sky over Cairo.
  String get label {
    final int c = code ?? 0;
    if (c == 0) return 'صافي';
    if (c <= 3) return 'شمس و سحاب';
    if (c == 45 || c == 48) return 'شبورة';
    if (c >= 51 && c <= 57) return 'رذاذ';
    if (c >= 61 && c <= 67) return 'مطر';
    if (c >= 71 && c <= 77) return 'تلج';
    if (c >= 80 && c <= 82) return 'مطر غزير';
    if (c >= 95) return 'رعد';
    return 'سحاب';
  }

  /// The line the greeting shows, or null when there is nothing honest to say.
  String? get line => tempC == null ? null : '$tempC° · $label';

  Future<void> load() async {
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final String? cached = prefs.getString(_cacheKey);
      if (cached != null && cached.isNotEmpty) {
        final Map<String, dynamic> d =
            jsonDecode(cached) as Map<String, dynamic>;
        final int at = d['at'] as int? ?? 0;
        final DateTime when = DateTime.fromMillisecondsSinceEpoch(at);
        if (DateTime.now().difference(when).inMinutes < 30) {
          tempC = (d['t'] as num?)?.round();
          code = (d['c'] as num?)?.round();
          if (hasData) return;
        }
      }
      final HttpClient client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8);
      try {
        final Uri uri = Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=30.0444'
          '&longitude=31.2357&current=temperature_2m,weather_code'
          '&timezone=Africa%2FCairo',
        );
        final HttpClientRequest req = await client.getUrl(uri);
        final HttpClientResponse res = await req.close();
        if (res.statusCode != 200) return;
        final String body = await res.transform(utf8.decoder).join();
        final Map<String, dynamic> d =
            jsonDecode(body) as Map<String, dynamic>;
        final Map<String, dynamic> cur =
            d['current'] as Map<String, dynamic>? ?? <String, dynamic>{};
        final int? t = (cur['temperature_2m'] as num?)?.round();
        final int? c = (cur['weather_code'] as num?)?.round();
        if (t == null) return;
        tempC = t;
        code = c ?? 0;
        await prefs.setString(
          _cacheKey,
          jsonEncode(<String, dynamic>{
            't': t,
            'c': code,
            'at': DateTime.now().millisecondsSinceEpoch,
          }),
        );
      } finally {
        client.close(force: true);
      }
    } catch (_) {
      // No network, no weather, no complaint.
    }
  }
}
