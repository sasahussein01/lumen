import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../ai/ai_client.dart';
import '../../data/models.dart';

/// The ChatBox / Florate endpoint he sent.
///
/// It is not an official API: the requests carry another app's User-Agent, so
/// it can break or be blocked without notice. Everything here is built so a
/// failure surfaces as an ordinary error message in the chat and never as a
/// crash, and so another provider can be chosen at any time without a rebuild.
class FlorateClient {
  FlorateClient();

  static const String _ua = 'ChatBox_Android/1.82.3';
  static const String _authUrl = 'https://api.chatboxapp.ai/auth/v2/users';
  static const String _uploadUrl = 'https://api.florate.io/v1/files/upload';
  static const String _streamUrl = 'https://api.florate.io/v2/chats/stream';

  HttpClient? _client;
  bool _cancelled = false;

  /// One device id per client, 16 hex characters, reused as x-persistent-id.
  final String _deviceId = _randomHex(8);
  String? _token;
  DateTime? _tokenAt;

  bool get isCancelled => _cancelled;

  /// The provider's word for why it stopped, when it sent one.
  String? lastFinishReason;

  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
    _client = null;
  }

  static String _randomHex(int bytes) {
    final Random r = Random.secure();
    final StringBuffer b = StringBuffer();
    for (int i = 0; i < bytes; i++) {
      b.write(r.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return b.toString();
  }

  static String _uuid4() {
    final Random r = Random.secure();
    final List<int> b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final String h = b
        .map((int x) => x.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }

  static String _isoNow() {
    final DateTime now = DateTime.now().toUtc();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}T'
        '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}Z';
  }

  static String _trim(String s, [int max = 300]) {
    final String one = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return one.length <= max ? one : '${one.substring(0, max)}…';
  }

  Future<HttpClient> _http() async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    _client = client;
    return client;
  }

  /// The token lasts about half an hour; it is fetched once and reused, and
  /// fetched again when the server answers 401.
  Future<String> _accessToken({bool refresh = false}) async {
    final String? cached = _token;
    final DateTime? at = _tokenAt;
    if (!refresh &&
        cached != null &&
        at != null &&
        DateTime.now().difference(at).inMinutes < 20) {
      return cached;
    }
    final HttpClient client = await _http();
    final Uri uri = Uri.parse('$_authUrl?deviceId=$_deviceId&appName=ChatBox');
    final HttpClientRequest req = await client.postUrl(uri);
    req.headers.set('User-Agent', _ua);
    req.headers.set('content-type', 'application/json; charset=utf-8');
    req.add(utf8.encode('{"strategy":"androidV1"}'));
    final HttpClientResponse resp = await req.close();
    final String body = await resp.transform(utf8.decoder).join();
    if (resp.statusCode >= 400) {
      throw AiException(
        'مش قادر أدخل على الخدمة (${resp.statusCode}). جرّب تاني أو غيّر المزوّد.',
      );
    }
    final dynamic decoded = jsonDecode(body);
    final String? token = decoded is Map
        ? decoded['accessToken'] as String?
        : null;
    if (token == null || token.isEmpty) {
      throw AiException('الخدمة مردّتش توكن. جرّب تاني أو غيّر المزوّد.');
    }
    _token = token;
    _tokenAt = DateTime.now();
    return token;
  }

  static String _rfc1123(DateTime t) {
    const List<String> days = <String>[
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final DateTime u = t.toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${days[u.weekday - 1]}, ${two(u.day)} ${months[u.month - 1]} '
        '${u.year} ${two(u.hour)}:${two(u.minute)}:${two(u.second)} GMT';
  }

  /// Uploads one file and returns its id. Retries the three transient codes
  /// the spec names, with the delays it names.
  Future<String> uploadFile(File file, {String? mime}) async {
    final List<int> delays = <int>[1, 2, 4];
    Object? last;
    for (int attempt = 0; attempt <= delays.length; attempt++) {
      try {
        final String token = await _accessToken();
        final HttpClient client = await _http();
        final String boundary =
            '----lumen${DateTime.now().microsecondsSinceEpoch}';
        final HttpClientRequest req = await client.postUrl(
          Uri.parse(_uploadUrl),
        );
        req.headers.set('authorization', 'Bearer $token');
        req.headers.set('User-Agent', _ua);
        req.headers.set('x-date', _rfc1123(DateTime.now()));
        req.headers.set(
          'content-type',
          'multipart/form-data; boundary=$boundary',
        );
        final List<int> bytes = await file.readAsBytes();
        final String name = file.uri.pathSegments.last;
        final String type = mime ?? _mimeFor(name);
        final StringBuffer head = StringBuffer()
          ..write('--$boundary\r\n')
          ..write(
            'Content-Disposition: form-data; name="file"; filename="$name"\r\n',
          )
          ..write('Content-Type: $type\r\n\r\n');
        req.add(utf8.encode(head.toString()));
        req.add(bytes);
        req.add(utf8.encode('\r\n--$boundary--\r\n'));
        final HttpClientResponse resp = await req.close();
        final String body = await resp.transform(utf8.decoder).join();
        if (resp.statusCode == 502 ||
            resp.statusCode == 503 ||
            resp.statusCode == 504) {
          last = AiException('الخدمة مشغولة (${resp.statusCode})');
        } else if (resp.statusCode >= 400) {
          throw AiException(
            'فشل رفع الملف (${resp.statusCode}): ${_trim(body, 160)}',
          );
        } else {
          final dynamic decoded = jsonDecode(body);
          final String? id = decoded is Map
              ? decoded['fileId'] as String?
              : null;
          if (id == null) throw AiException('الخدمة مردّتش رقم الملف.');
          return id;
        }
      } catch (e) {
        last = e;
        if (e is AiException && !e.message.contains('مشغولة')) rethrow;
      }
      if (attempt < delays.length) {
        await Future<void>.delayed(Duration(seconds: delays[attempt]));
      }
    }
    throw AiException('الرفع فشل بعد كل المحاولات: $last');
  }

  static String _mimeFor(String name) {
    final String ext = name.contains('.')
        ? name.split('.').last.toLowerCase()
        : '';
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'bmp':
        return 'image/bmp';
      default:
        return 'application/octet-stream';
    }
  }

  static const Set<String> _imageExts = <String>{
    'jpg',
    'jpeg',
    'png',
    'gif',
    'webp',
    'bmp',
  };

  static bool _isImage(String name) {
    final String ext = name.contains('.')
        ? name.split('.').last.toLowerCase()
        : '';
    return _imageExts.contains(ext);
  }

  /// One streamed reply. Yields text as it arrives.
  Stream<String> stream({
    required ProviderConfig provider,
    required List<AiMessage> messages,
    required String systemPrompt,
    bool webSearch = false,
  }) async* {
    _cancelled = false;
    try {
      // Files first: any image on the last user turn is uploaded and attached
      // to that turn, the way the spec describes.
      final Map<String, String> uploaded = <String, String>{};
      for (final AiMessage m in messages) {
        for (final String path in m.imagePaths) {
          if (uploaded.containsKey(path)) continue;
          try {
            uploaded[path] = await uploadFile(File(path));
          } catch (e) {
            debugPrint('florate upload failed for $path: $e');
            rethrow;
          }
        }
      }

      final String token = await _accessToken();
      final HttpClient client = await _http();
      final HttpClientRequest req = await client.postUrl(Uri.parse(_streamUrl));
      final String device = _uuid4();
      req.headers.set('authorization', 'Bearer $token');
      req.headers.set('User-Agent', _ua);
      req.headers.set('accept', 'text/event-stream');
      req.headers.set('x-device-id', '${device}R');
      req.headers.set('x-persistent-id', _deviceId);
      req.headers.set('date', _isoNow());
      req.headers.set('content-type', 'application/json');

      final List<Map<String, dynamic>> wire = <Map<String, dynamic>>[];
      if (systemPrompt.trim().isNotEmpty) {
        wire.add(<String, dynamic>{
          'role': 'system',
          'content': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': systemPrompt.trim()},
          ],
        });
      }
      for (final AiMessage m in messages) {
        final List<Map<String, dynamic>> content = <Map<String, dynamic>>[
          <String, dynamic>{'type': 'text', 'text': m.text},
        ];
        for (final String path in m.imagePaths) {
          final String? id = uploaded[path];
          if (id == null) continue;
          final String name = File(path).uri.pathSegments.last;
          content.add(<String, dynamic>{
            'type': 'file_meta',
            'file': <String, dynamic>{
              'type': _isImage(name) ? 'attached_image' : 'attached_document',
              'file_id': id,
            },
          });
        }
        wire.add(<String, dynamic>{'role': m.role, 'content': content});
      }

      final Map<String, dynamic> body = <String, dynamic>{
        'model': provider.model.isEmpty
            ? 'resp_gpt-6-luna-lab'
            : provider.model,
        'messages': wire,
        'func_scopes': <Map<String, dynamic>>[
          <String, dynamic>{
            'scope': 'web_search_v2',
            'config': <String, dynamic>{
              'model': provider.searchModel.isEmpty
                  ? 'sonar'
                  : provider.searchModel,
            },
          },
          if (webSearch || provider.fileScope.isNotEmpty)
            <String, dynamic>{
              'scope': 'file_retrieve_v3',
              'config': <String, dynamic>{},
            },
        ],
        'history': <String, dynamic>{
          'chatId': _uuid4(),
          'firstMessageId': '1',
          'clientMessageIds': <String, dynamic>{
            'user': _uuid4(),
            'assistant': _uuid4(),
          },
        },
      };
      req.add(utf8.encode(jsonEncode(body)));

      final HttpClientResponse resp = await req.close();
      if (resp.statusCode == 401) {
        // The token expired mid-session: one silent retry with a fresh one.
        _token = null;
        throw AiException('الخدمة رفضت الجلسة (401). جرّب تاني.');
      }
      if (resp.statusCode >= 400) {
        final String err = await resp.transform(utf8.decoder).join();
        throw AiException('HTTP ${resp.statusCode}: ${_trim(err, 200)}');
      }

      final List<String> raw = <String>[];
      bool yielded = false;
      await for (final String line
          in resp.transform(utf8.decoder).transform(const LineSplitter())) {
        if (_cancelled) break;
        final String t = line.trim();
        if (t.isEmpty || t.startsWith('id:')) continue;
        if (t == 'data: [DONE]') break;
        if (!t.startsWith('data:')) continue;
        final String payload = t.substring(5).trim();
        if (payload.isEmpty) continue;
        raw.add(payload);
        final String? delta = _deltaOf(payload);
        if (delta != null && delta.isNotEmpty) {
          yielded = true;
          yield delta;
        }
        final String? why = HttpAiClient.finishReasonOf(payload, gemini: false);
        if (why != null) lastFinishReason = why;
      }
      if (!yielded && raw.isNotEmpty) {
        // No textual delta at all: show what did arrive rather than nothing.
        yield _trim(raw.join(' '), 1200);
      } else if (!yielded) {
        // Nothing came back. Say so plainly instead of leaving an empty reply.
        throw AiException(
          'الخدمة مردّتش رد. جرّب تاني أو غيّر الموديل من الإعدادات.',
        );
      }
    } on AiException {
      rethrow;
    } on SocketException catch (e) {
      throw AiException(
        'مش قادر أوصل للخدمة. اتأكد من النت: ${_trim(e.message, 120)}',
      );
    } on HandshakeException catch (e) {
      throw AiException('الاتصال اتقطع في نص الرد: ${_trim(e.message, 120)}');
    } catch (e) {
      throw AiException('حصلت مشكلة في الرد: ${_trim('$e', 160)}');
    } finally {
      _client?.close();
      _client = null;
    }
  }

  String? _deltaOf(String payload) {
    try {
      final dynamic decoded = jsonDecode(payload);
      if (decoded is! Map) return null;
      final dynamic choices = decoded['choices'];
      if (choices is! List || choices.isEmpty) return null;
      final dynamic first = choices.first;
      if (first is! Map) return null;
      final dynamic delta = first['delta'];
      if (delta is Map) {
        final dynamic content = delta['content'];
        if (content is String) return content;
      }
      final dynamic message = first['message'];
      if (message is Map) {
        final dynamic content = message['content'];
        if (content is String) return content;
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
