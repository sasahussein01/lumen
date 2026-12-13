import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../data/models.dart';
import 'florate_client.dart';

class AiMessage {
  const AiMessage({
    required this.role,
    required this.text,
    this.imagePaths = const <String>[],
  });

  final String role; // system | user | assistant
  final String text;
  final List<String> imagePaths;
}

class AiException implements Exception {
  AiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Plain HTTP client for the two keyless providers plus any OpenAI-compatible API.
class HttpAiClient {
  HttpClient? _client;
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  /// Why the model stopped, as the provider reported it. 'length' (or
  /// 'MAX_TOKENS' from Gemini) means the answer was cut off by the length
  /// limit rather than finished. Null when the provider did not say.
  String? lastFinishReason;

  void cancel() {
    _florate.cancel();
    _cancelled = true;
    _client?.close(force: true);
    _client = null;
  }

  static const String _mobileUa =
      'Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

  static String _join(String base, String path) {
    String b = base.trim();
    while (b.endsWith('/')) {
      b = b.substring(0, b.length - 1);
    }
    return '$b$path';
  }

  Future<List<String>> listModels(ProviderConfig provider) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 25);
    try {
      final Uri uri = provider.isFreeAi
          ? Uri.parse('https://api.free.ai/v1/models')
          : Uri.parse(_join(provider.baseUrl, '/models'));
      final HttpClientRequest req = await client.getUrl(uri);
      req.headers.set('accept', 'application/json');
      if (provider.isFreeAi) {
        req.headers.set('origin', 'https://free.ai');
        req.headers.set('user-agent', _mobileUa);
      } else if (provider.apiKey.isNotEmpty) {
        req.headers.set('authorization', 'Bearer ${provider.apiKey}');
      }
      final HttpClientResponse resp = await req.close();
      final String body = await resp.transform(utf8.decoder).join();
      if (resp.statusCode >= 400) {
        throw AiException('HTTP ${resp.statusCode}');
      }
      final dynamic obj = jsonDecode(body);
      final List<String> out = <String>[];
      if (obj is Map && obj['models'] is List) {
        for (final dynamic m in obj['models'] as List<dynamic>) {
          if (m is Map) {
            final String? type = m['type']?.toString();
            if (type != null && type != 'chat' && type != 'code') continue;
            final String? id = m['id']?.toString();
            if (id != null && id.isNotEmpty) out.add(id);
          }
        }
      } else if (obj is Map && obj['data'] is List) {
        for (final dynamic m in obj['data'] as List<dynamic>) {
          if (m is Map && m['id'] != null) out.add(m['id'].toString());
        }
      }
      return out;
    } on AiException {
      rethrow;
    } catch (e) {
      throw AiException('$e');
    } finally {
      client.close(force: true);
    }
  }

  /// Gemini's own streaming shape: contents + systemInstruction, SSE frames
  /// carrying candidates[].content.parts[].text. One request per message, and
  /// an error is raised as an AiException so the caller can fall back.
  Stream<String> _geminiStream({
    required ProviderConfig provider,
    required List<AiMessage> messages,
    required double temperature,
    required int maxTokens,
    required String systemPrompt,
  }) async* {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    _client = client;
    _cancelled = false;
    try {
      final String model = provider.model.trim().isEmpty
          ? 'gemini-3.8-flash'
          : provider.model.trim();
      final Uri uri = Uri.parse(
        '${_join(provider.baseUrl, '/models/$model:streamGenerateContent')}'
        '?alt=sse',
      );
      final HttpClientRequest req = await client.postUrl(uri);
      req.headers.set('content-type', 'application/json');
      req.headers.set('x-goog-api-key', provider.apiKey);
      final String sys = <String>[
        if (systemPrompt.trim().isNotEmpty) systemPrompt.trim(),
        for (final AiMessage m in messages)
          if (m.role == 'system' && m.text.trim().isNotEmpty) m.text.trim(),
      ].join('\n\n');
      final List<Map<String, dynamic>> contents = <Map<String, dynamic>>[];
      for (final AiMessage m in messages) {
        if (m.role == 'system') continue;
        final List<Map<String, dynamic>> parts = <Map<String, dynamic>>[];
        if (m.text.trim().isNotEmpty) {
          parts.add(<String, dynamic>{'text': m.text});
        }
        // The picture itself goes to the model, not just its name: he can
        // photograph a page or a screen and ask about it.
        for (final String path in m.imagePaths) {
          try {
            final File f = File(path);
            if (!f.existsSync()) continue;
            parts.add(<String, dynamic>{
              'inline_data': <String, dynamic>{
                'mime_type': _mimeOf(path),
                'data': base64Encode(f.readAsBytesSync()),
              },
            });
          } catch (_) {}
        }
        if (parts.isEmpty) continue;
        contents.add(<String, dynamic>{
          'role': m.role == 'assistant' ? 'model' : 'user',
          'parts': parts,
        });
      }
      req.add(
        utf8.encode(
          jsonEncode(<String, dynamic>{
            if (sys.isNotEmpty)
              'systemInstruction': <String, dynamic>{
                'parts': <Map<String, dynamic>>[
                  <String, dynamic>{'text': sys},
                ],
              },
            'contents': contents,
            'generationConfig': <String, dynamic>{
              'temperature': temperature,
              'maxOutputTokens': maxTokens,
              // On the quick and balanced settings the model was spending most
              // of its tokens thinking before it said anything. The deep
              // setting keeps its budget.
              if (maxTokens < 4096)
                'thinkingConfig': <String, dynamic>{'thinkingBudget': 0},
            },
          }),
        ),
      );
      final HttpClientResponse resp = await req.close();
      if (resp.statusCode >= 400) {
        final String body = await resp.transform(utf8.decoder).join();
        throw AiException('HTTP ${resp.statusCode} ${_geminiMessage(body)}');
      }
      String carry = '';
      await for (final String chunk in resp.transform(utf8.decoder)) {
        if (_cancelled) return;
        carry += chunk;
        while (carry.contains('\n')) {
          final int at = carry.indexOf('\n');
          final String line = carry.substring(0, at).trim();
          carry = carry.substring(at + 1);
          if (!line.startsWith('data:')) continue;
          final String payload = line.substring(5).trim();
          if (payload.isEmpty || payload == '[DONE]') continue;
          final String? text = geminiTextOf(payload);
          if (text != null && text.isNotEmpty) yield text;
          final String? why = finishReasonOf(payload, gemini: true);
          if (why != null) lastFinishReason = why;
        }
      }
    } on AiException {
      rethrow;
    } catch (e) {
      throw AiException('$e');
    } finally {
      client.close(force: true);
    }
  }

  static String _mimeOf(String path) {
    final String p = path.toLowerCase();
    if (p.endsWith('.png')) return 'image/png';
    if (p.endsWith('.webp')) return 'image/webp';
    if (p.endsWith('.gif')) return 'image/gif';
    if (p.endsWith('.heic')) return 'image/heic';
    return 'image/jpeg';
  }

  /// The words in one SSE frame, if it carries any.
  static String? geminiTextOf(String json) {
    try {
      final Object? obj = jsonDecode(json);
      if (obj is! Map) return null;
      final Object? candidates = obj['candidates'];
      if (candidates is! List || candidates.isEmpty) return null;
      final Object? content = (candidates.first as Map)['content'];
      if (content is! Map) return null;
      final Object? parts = content['parts'];
      if (parts is! List) return null;
      final StringBuffer out = StringBuffer();
      for (final Object? p in parts) {
        if (p is Map && p['text'] is String) out.write(p['text'] as String);
      }
      return out.toString();
    } catch (_) {
      return null;
    }
  }

  /// The provider's own word for why it stopped, when it sent one.
  static String? finishReasonOf(String json, {required bool gemini}) {
    try {
      final Object? obj = jsonDecode(json);
      if (obj is! Map) return null;
      if (gemini) {
        final Object? candidates = obj['candidates'];
        if (candidates is List && candidates.isNotEmpty) {
          final Object? first = candidates.first;
          if (first is Map && first['finishReason'] is String) {
            return first['finishReason'] as String;
          }
        }
        return null;
      }
      final Object? choices = obj['choices'];
      if (choices is List && choices.isNotEmpty) {
        final Object? first = choices.first;
        if (first is Map && first['finish_reason'] is String) {
          return first['finish_reason'] as String;
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// The API's own explanation of a refusal, short enough for a step row.
  static String _geminiMessage(String body) {
    try {
      final Object? d = jsonDecode(body);
      if (d is Map && d['error'] is Map) {
        final Map e = d['error'] as Map;
        final String s = '${e['status'] ?? ''} ${e['message'] ?? ''}'.trim();
        return s.length > 160 ? s.substring(0, 160) : s;
      }
    } catch (_) {}
    return body.length > 160 ? body.substring(0, 160) : body;
  }

  final FlorateClient _florate = FlorateClient();

  Stream<String> stream({
    required ProviderConfig provider,
    required List<AiMessage> messages,
    required double temperature,
    required int maxTokens,
    String systemPrompt = '',
    bool webSearch = false,
  }) async* {
    lastFinishReason = null;
    _florate.lastFinishReason = null;
    if (provider.isGemini) {
      yield* _geminiStream(
        provider: provider,
        messages: messages,
        temperature: temperature,
        maxTokens: maxTokens,
        systemPrompt: systemPrompt,
      );
      return;
    }
    if (provider.isFlorate) {
      yield* _florate.stream(
        provider: provider,
        messages: messages,
        systemPrompt: systemPrompt,
        webSearch: webSearch,
      );
      return;
    }
    _cancelled = false;
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    _client = client;
    try {
      final Uri uri = provider.isFreeAi
          ? Uri.parse('https://api.free.ai/v1/chat/')
          : Uri.parse(_join(provider.baseUrl, '/chat/completions'));
      final HttpClientRequest req = await client.postUrl(uri);
      req.headers.set('content-type', 'application/json');
      req.headers.set('accept', '*/*');
      if (provider.isFreeAi) {
        req.headers.set('origin', 'https://free.ai');
        req.headers.set('referer', 'https://free.ai/');
        req.headers.set('user-agent', _mobileUa);
      } else if (provider.apiKey.isNotEmpty) {
        req.headers.set('authorization', 'Bearer ${provider.apiKey}');
      }

      final List<Map<String, dynamic>> wire = <Map<String, dynamic>>[];
      for (final AiMessage m in messages) {
        wire.add(_encodeMessage(m, provider));
      }
      final Map<String, dynamic> body = provider.isFreeAi
          ? <String, dynamic>{
              'messages': wire,
              'model': provider.model,
              'stream': true,
            }
          : <String, dynamic>{
              'model': provider.model,
              'messages': wire,
              'stream': true,
              'temperature': temperature,
              'max_tokens': maxTokens,
            };
      req.add(utf8.encode(jsonEncode(body)));
      final HttpClientResponse resp = await req.close();
      if (resp.statusCode >= 400) {
        final String err = await resp.transform(utf8.decoder).join();
        throw AiException('HTTP ${resp.statusCode}: ${_trim(err)}');
      }
      final Stream<String> lines = resp
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      await for (final String raw in lines) {
        if (_cancelled) break;
        String line = raw.trim();
        if (line.isEmpty) continue;
        if (line.startsWith('data:')) line = line.substring(5).trim();
        if (line == '[DONE]') break;
        if (!line.startsWith('{')) continue;
        try {
          final dynamic obj = jsonDecode(line);
          if (obj is! Map) continue;
          final String? piece = _extractDelta(obj);
          if (piece != null && piece.isNotEmpty) yield piece;
          final String? why = finishReasonOf(line, gemini: false);
          if (why != null) lastFinishReason = why;
        } catch (_) {
          // Ignore keep-alive or partial frames.
        }
      }
    } on AiException {
      rethrow;
    } catch (e) {
      if (!_cancelled) throw AiException('$e');
    } finally {
      client.close(force: true);
      if (identical(_client, client)) _client = null;
    }
  }

  Map<String, dynamic> _encodeMessage(AiMessage m, ProviderConfig provider) {
    if (m.imagePaths.isEmpty) {
      return <String, dynamic>{'role': m.role, 'content': m.text};
    }
    final List<Map<String, dynamic>> parts = <Map<String, dynamic>>[
      if (m.text.isNotEmpty) <String, dynamic>{'type': 'text', 'text': m.text},
    ];
    for (final String path in m.imagePaths) {
      try {
        final File f = File(path);
        if (!f.existsSync()) continue;
        final String b64 = base64Encode(f.readAsBytesSync());
        final String ext = path.toLowerCase().endsWith('.png') ? 'png' : 'jpeg';
        parts.add(<String, dynamic>{
          'type': 'image_url',
          'image_url': <String, dynamic>{'url': 'data:image/$ext;base64,$b64'},
        });
      } catch (_) {}
    }
    if (provider.isFreeAi) {
      // The free.ai endpoint is text-only; fall back to a plain string.
      return <String, dynamic>{'role': m.role, 'content': m.text};
    }
    return <String, dynamic>{'role': m.role, 'content': parts};
  }

  String? _extractDelta(Map<dynamic, dynamic> obj) {
    final dynamic choices = obj['choices'];
    if (choices is List && choices.isNotEmpty) {
      final dynamic first = choices.first;
      if (first is Map) {
        final dynamic delta = first['delta'];
        if (delta is Map && delta['content'] is String) {
          return delta['content'] as String;
        }
        final dynamic message = first['message'];
        if (message is Map && message['content'] is String) {
          return message['content'] as String;
        }
        final dynamic text = first['text'];
        if (text is String) return text;
      }
    }
    final dynamic content = obj['content'];
    if (content is String) return content;
    final dynamic delta = obj['delta'];
    if (delta is String) return delta;
    return null;
  }

  String _trim(String s) {
    final String t = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.length <= 200 ? t : '${t.substring(0, 200)}...';
  }
}

/// A test hook: the SSE parsing is the one part of the Gemini path that can be
/// checked without a key, so it is reachable from tests.
class AiHttpClientTestHook {
  static String? geminiText(String frame) => HttpAiClient.geminiTextOf(frame);
}
