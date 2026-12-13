import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart' show kGeminiKey;
import 'audio_level.dart';

/// One of the Egyptian voices he can pick between. [name] is what he sees; the
/// code name is the service's, and it never reaches the screen.
class EgyptianVoiceOption {
  const EgyptianVoiceOption({
    required this.id,
    required this.name,
    required this.note,
  });

  final String id;
  final String name;
  final String note;
}

/// The Egyptian voice that comes over the network: Gemini's speech service on
/// his own free key. It is the voice he actually hears when there is a
/// connection, because the offline engine can only read standard Arabic.
///
/// Three rules shape this class, all of them about a free tier that is three
/// requests a minute and ten a day:
///  * one request per whole message, never per sentence;
///  * every clip is kept on disk and replayed instead of paid for again, so the
///    four sample lines cost four requests once and nothing after that;
///  * when the limit is hit or the network drops, it returns nothing and the
///    caller speaks with the bundled engine. It never goes quiet.
class EgyptianVoice {
  EgyptianVoice._();

  static final EgyptianVoice instance = EgyptianVoice._();

  /// Baked in at build time from a private repo secret, never in the source.
  static const String buildKey = kGeminiKey;
  static const String buildVoice = String.fromEnvironment(
    'LUMEN_TTS_VOICE',
    defaultValue: 'ar-eg-assistant-11',
  );

  static const String endpoint =
      'https://generativelanguage.googleapis.com/v1beta/interactions';
  static const String model = 'gemini-3.8-flash-tts';

  /// 8 kHz mu-law: about 8 KB per second instead of 48, which is what his
  /// connection can carry. It is wrapped in a wav header so Android plays it.
  static const int sampleRate = 8000;

  static const String style =
      'a warm, casual Egyptian friend from Cairo talking to someone he knows, '
      'relaxed and quick, not a newsreader and not formal';

  /// The free tier, in the numbers his own rate-limit page shows.
  static const int perMinute = 3;
  static const int perDay = 10;

  static const String _prefsVoice = 'lumen.tts.voice';
  static const String _prefsDay = 'lumen.tts.day';
  static const String _prefsCount = 'lumen.tts.count';
  static const String _prefsRecent = 'lumen.tts.recent';

  static const List<EgyptianVoiceOption> voices = <EgyptianVoiceOption>[
    EgyptianVoiceOption(
      id: 'ar-eg-assistant-11',
      name: 'طارق',
      note: 'صوت راجل واضح، زي مساعد شخصي',
    ),
    EgyptianVoiceOption(
      id: 'ar-eg-assistant-6',
      name: 'شادي',
      note: 'صوت شبابي، أخف وأسرع',
    ),
    EgyptianVoiceOption(
      id: 'ar-eg-assistant-3',
      name: 'عم رجب',
      note: 'صوت راجل كبير، غليظ وهادي',
    ),
    EgyptianVoiceOption(
      id: 'ar-eg-assistant-7',
      name: 'سلمى',
      note: 'صوت بنت شابة، دافية',
    ),
  ];

  final AudioPlayer _player = AudioPlayer();

  String? _voice;
  String? _lastError;
  bool _speaking = false;

  bool get configured => buildKey.isNotEmpty;
  bool get speaking => _speaking;
  String? get lastError => _lastError;

  /// The voice in use: his pick from settings, otherwise the one baked in.
  String get voiceId => _voice ?? buildVoice;

  EgyptianVoiceOption get option => voices.firstWhere(
    (EgyptianVoiceOption v) => v.id == voiceId,
    orElse: () => voices.first,
  );

  Future<void> load() async {
    if (_voice != null) return;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _voice = prefs.getString(_prefsVoice) ?? buildVoice;
  }

  Future<void> choose(String id) async {
    _voice = id;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsVoice, id);
  }

  /// How many requests are left today, for the settings row.
  Future<int> leftToday() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_prefsDay) != _today) return perDay;
    return (perDay - (prefs.getInt(_prefsCount) ?? 0)).clamp(0, perDay);
  }

  static String get _today {
    final DateTime now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  Future<bool> _takeSlot() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (prefs.getString(_prefsDay) != _today) {
      await prefs.setString(_prefsDay, _today);
      await prefs.setInt(_prefsCount, 0);
      await prefs.setStringList(_prefsRecent, <String>[]);
    }
    final int used = prefs.getInt(_prefsCount) ?? 0;
    if (used >= perDay) {
      _lastError = 'خلصت حصة النهاردة من الصوت الأونلاين.';
      return false;
    }
    final List<String> recent = prefs.getStringList(_prefsRecent) ?? <String>[];
    final List<int> stamps = recent
        .map((String s) => int.tryParse(s) ?? 0)
        .where((int ms) => now - ms < 60000)
        .toList();
    if (stamps.length >= perMinute) {
      _lastError = 'الحصة بتتجدد كل دقيقة. هستعمل الصوت التاني دلوقتي.';
      return false;
    }
    stamps.add(now);
    await prefs.setStringList(
      _prefsRecent,
      stamps.map((int ms) => ms.toString()).toList(),
    );
    await prefs.setInt(_prefsCount, used + 1);
    return true;
  }

  Future<Directory> _cacheDir() async {
    final Directory docs = await getApplicationDocumentsDirectory();
    final Directory dir = Directory('${docs.path}/egyptian_voice')
      ..createSync(recursive: true);
    return dir;
  }

  static String cacheKey(String text, String voice) =>
      sha256.convert(utf8.encode('$voice|$text')).toString();

  /// The clip if it is already on disk. No request, no quota.
  Future<String?> cached(String text) async {
    await load();
    final File f = File(
      '${(await _cacheDir()).path}/${cacheKey(text, voiceId)}.wav',
    );
    if (f.existsSync() && f.lengthSync() > 512) return f.path;
    return null;
  }

  /// Speaks [text] over the network. False means "use another engine".
  Future<bool> speak(String text, {String? voiceOverride}) async {
    final String? path = await render(text, voiceOverride: voiceOverride);
    if (path == null) return false;
    try {
      await _player.stop();
      await _player.setFilePath(path);
      unawaited(AudioLevel.track(_player, path));
      _speaking = true;
      unawaited(
        _player.play().whenComplete(() => _speaking = false).catchError((_) {
          _speaking = false;
        }),
      );
      return true;
    } catch (e) {
      _lastError = _short(e);
      _speaking = false;
      return false;
    }
  }

  /// A wav file for [text], from the cache when it is there. Null means the
  /// caller should fall back.
  Future<String?> render(String text, {String? voiceOverride}) async {
    await load();
    if (!configured) {
      _lastError = 'مفيش مفتاح للصوت الأونلاين في النسخة دي.';
      return null;
    }
    final String voice = voiceOverride ?? voiceId;
    final Directory dir = await _cacheDir();
    final File hit = File('${dir.path}/${cacheKey(text, voice)}.wav');
    if (hit.existsSync() && hit.lengthSync() > 512) return hit.path;
    for (int attempt = 0; attempt < 2; attempt++) {
      if (!await _takeSlot()) return null;
      try {
        final Uint8List audio = await _request(text, voice);
        hit.writeAsBytesSync(_wrapMulaw(audio));
        _lastError = null;
        return hit.path;
      } catch (e) {
        _lastError = _short(e);
        // A dropped connection is worth one more try; a refusal is not.
        if (!_worthRetry(e)) return null;
      }
    }
    return null;
  }

  static bool _worthRetry(Object e) {
    final String s = e.toString();
    return !s.contains('429') &&
        !s.contains('400') &&
        !s.contains('403') &&
        !s.contains('RESOURCE_EXHAUSTED');
  }

  /// One request, one whole message.
  Future<Uint8List> _request(String text, String voice) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final HttpClientRequest req = await client.postUrl(Uri.parse(endpoint));
      req.headers.set('x-goog-api-key', buildKey);
      req.headers.contentType = ContentType.json;
      req.add(
        utf8.encode(
          jsonEncode(<String, Object>{
            'model': model,
            'input': <Object>[
              <String, Object>{
                'type': 'user_input',
                'content': <Object>[
                  <String, Object>{
                    'type': 'text',
                    'text': text,
                    'annotations': <Object>[
                      <String, Object>{
                        'type': 'speech_metadata',
                        'style': style,
                      },
                    ],
                  },
                ],
              },
            ],
            'response_format': <String, Object>{
              'type': 'audio',
              'mime_type': 'audio/mulaw',
              'sample_rate': sampleRate,
            },
            'generation_config': <String, Object>{
              'speech_config': <Object>[
                <String, Object>{'voice': voice},
              ],
            },
          }),
        ),
      );
      final HttpClientResponse res = await req.close().timeout(
        const Duration(seconds: 30),
      );
      final String body = await utf8.decoder.bind(res).join();
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}: ${_message(body)}');
      }
      final Object? decoded = jsonDecode(body);
      final String? data = _findData(decoded);
      if (data == null || data.isEmpty) {
        throw const FormatException('الرد مافيهوش صوت.');
      }
      return base64Decode(data);
    } finally {
      client.close();
    }
  }

  /// The audio sits in steps[].content[].data; the first block that has it wins.
  static String? _findData(Object? node) {
    if (node is Map) {
      final Object? data = node['data'];
      if (data is String && data.isNotEmpty) return data;
      for (final Object? v in node.values) {
        final String? found = _findData(v);
        if (found != null) return found;
      }
    } else if (node is List) {
      for (final Object? v in node) {
        final String? found = _findData(v);
        if (found != null) return found;
      }
    }
    return null;
  }

  static String _message(String body) {
    try {
      final Object? d = jsonDecode(body);
      if (d is Map && d['error'] is Map) {
        final Map e = d['error'] as Map;
        return '${e['status'] ?? ''} ${e['message'] ?? ''}'.trim();
      }
    } catch (_) {}
    return body.length > 120 ? body.substring(0, 120) : body;
  }

  /// mu-law bytes wrapped in a wav container, which is what Android plays.
  static Uint8List _wrapMulaw(Uint8List raw) {
    final int dataBytes = raw.length;
    final Uint8List out = Uint8List(44 + dataBytes);
    final ByteData header = ByteData.view(out.buffer, 0, 44);
    void ascii(int at, String s) {
      for (int i = 0; i < s.length; i++) {
        out[at + i] = s.codeUnitAt(i);
      }
    }

    ascii(0, 'RIFF');
    header.setUint32(4, 36 + dataBytes, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 7, Endian.little); // mu-law
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate, Endian.little);
    header.setUint16(32, 1, Endian.little);
    header.setUint16(34, 8, Endian.little);
    ascii(36, 'data');
    header.setUint32(40, dataBytes, Endian.little);
    out.setRange(44, 44 + dataBytes, raw);
    return out;
  }

  Future<void> stop() async {
    _speaking = false;
    try {
      await _player.stop();
    } catch (_) {}
  }

  static String _short(Object e) {
    final String raw = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    return raw.length > 160 ? '${raw.substring(0, 160)}…' : raw;
  }
}
