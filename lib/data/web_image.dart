import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

/// Pictures that appear inside a reply.
///
/// These are fetched with the app's own client rather than through
/// [Image.network], for three reasons: one place to set the user agent that the
/// image hosts actually answer, one cache so a reply that scrolls off and back
/// does not refetch, and one honest failure path so a dead address shows the
/// site it came from instead of a broken box.
class WebImages {
  WebImages._();

  static const String _ua =
      'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36';

  /// Bytes already fetched, keyed by address.
  static final Map<String, Uint8List> cache = <String, Uint8List>{};

  /// Addresses that failed, so a broken picture is not retried on every frame.
  static final Set<String> failed = <String>{};

  /// Seeds the cache. Used by the frame tests so a real picture can be rendered
  /// without the test harness stubbing the network.
  static void put(String url, Uint8List bytes) => cache[url] = bytes;

  static const int _maxBytes = 6 * 1024 * 1024;

  static Future<Uint8List?> fetch(
    String url, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final Uint8List? hit = cache[url];
    if (hit != null) return hit;
    if (failed.contains(url)) return null;
    final Uri? uri = Uri.tryParse(url);
    if (uri == null || !uri.isScheme('http') && !uri.isScheme('https')) {
      failed.add(url);
      return null;
    }
    final HttpClient client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = _ua;
    try {
      final HttpClientRequest req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'image/*,*/*;q=0.8');
      final HttpClientResponse res = await req.close().timeout(timeout);
      if (res.statusCode != 200) {
        failed.add(url);
        return null;
      }
      final List<int> bytes = <int>[];
      await for (final List<int> chunk in res.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > _maxBytes) {
          failed.add(url);
          return null;
        }
      }
      if (bytes.isEmpty) {
        failed.add(url);
        return null;
      }
      final Uint8List data = Uint8List.fromList(bytes);
      cache[url] = data;
      return data;
    } catch (_) {
      failed.add(url);
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
