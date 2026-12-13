import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// One ayah: the words, its place in the surah, and its number across the whole
/// Quran, which is what the recitation files are named by.
class Ayah {
  const Ayah({
    required this.numberInSurah,
    required this.globalNumber,
    required this.text,
  });

  final int numberInSurah;
  final int globalNumber;
  final String text;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'n': numberInSurah,
    'g': globalNumber,
    't': text,
  };

  static Ayah? fromJson(Map<String, dynamic> d) {
    final int? n = (d['n'] as num?)?.toInt();
    final int? g = (d['g'] as num?)?.toInt();
    final String? t = d['t'] as String?;
    if (n == null || g == null || t == null) return null;
    return Ayah(numberInSurah: n, globalNumber: g, text: t);
  }
}

/// The text of a surah, from alquran.cloud, cached on the phone so opening a
/// surah he read before costs nothing and works without a connection.
class QuranText {
  QuranText._();

  static final QuranText instance = QuranText._();

  /// Test-only stand-in.
  Map<int, List<Ayah>>? _debug;

  void debugSet(Map<int, List<Ayah>> surahs) => _debug = surahs;

  Future<List<Ayah>> surah(int number) async {
    if (_debug != null) return _debug![number] ?? <Ayah>[];
    final Directory dir = await _dir();
    final File file = File('${dir.path}/surah-$number.json');
    if (file.existsSync()) {
      try {
        final List<dynamic> raw = jsonDecode(file.readAsStringSync()) as List<dynamic>;
        final List<Ayah> ayahs = <Ayah>[];
        for (final dynamic one in raw) {
          if (one is Map<String, dynamic>) {
            final Ayah? a = Ayah.fromJson(one);
            if (a != null) ayahs.add(a);
          }
        }
        if (ayahs.isNotEmpty) return ayahs;
      } catch (_) {
        // A broken cache is not an answer; fall through and fetch.
      }
    }
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final Uri uri = Uri.parse(
        'https://api.alquran.cloud/v1/surah/$number/quran-uthmani',
      );
      final HttpClientRequest req = await client.getUrl(uri);
      final HttpClientResponse res = await req.close();
      if (res.statusCode != 200) return <Ayah>[];
      final String body = await res.transform(utf8.decoder).join();
      final Map<String, dynamic> d = jsonDecode(body) as Map<String, dynamic>;
      final Map<String, dynamic> data =
          d['data'] as Map<String, dynamic>? ?? <String, dynamic>{};
      final List<dynamic> list = data['ayahs'] as List<dynamic>? ?? <dynamic>[];
      final List<Ayah> ayahs = <Ayah>[];
      for (final dynamic one in list) {
        if (one is! Map<String, dynamic>) continue;
        final String text = (one['text'] as String? ?? '').replaceAll('\uFEFF', '').trim();
        final int? g = (one['number'] as num?)?.toInt();
        final int? n = (one['numberInSurah'] as num?)?.toInt();
        if (text.isEmpty || g == null || n == null) continue;
        ayahs.add(Ayah(numberInSurah: n, globalNumber: g, text: text));
      }
      if (ayahs.isNotEmpty) {
        try {
          file.writeAsStringSync(
            jsonEncode(ayahs.map((Ayah a) => a.toJson()).toList()),
          );
        } catch (_) {}
      }
      return ayahs;
    } catch (_) {
      return <Ayah>[];
    } finally {
      client.close(force: true);
    }
  }

  Future<Directory> _dir() async {
    final Directory docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/quran')..createSync(recursive: true);
  }
}
