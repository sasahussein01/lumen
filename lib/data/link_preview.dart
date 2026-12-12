import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// What the composer shows while the user types a link: a title, the site it
/// comes from, and a picture when the page offers one.
class LinkMeta {
  const LinkMeta({
    required this.url,
    required this.title,
    required this.host,
    this.image,
    this.description = '',
    this.github = false,
    this.imageBytes,
  });

  final String url;
  final String title;
  final String host;
  final String? image;
  final String description;
  final bool github;

  /// Decoded picture bytes when the caller already has them.
  final Uint8List? imageBytes;

  LinkMeta copyWith({String? title, String? image, String? description}) {
    return LinkMeta(
      url: url,
      title: title ?? this.title,
      host: host,
      image: image ?? this.image,
      description: description ?? this.description,
      github: github,
      imageBytes: imageBytes,
    );
  }
}

/// Resolves link cards without any API key: the URL itself gives a usable card
/// immediately (host, path, and for GitHub the owner/repo plus its generated
/// social image), and the page's own Open Graph tags fill in the rest when the
/// network answers.
class LinkPreview {
  LinkPreview._();

  static final RegExp _pattern = RegExp(r'https?://[^\s<>"\]\)]+');

  static final Map<String, LinkMeta> _cache = <String, LinkMeta>{};

  /// Widget tests render the card from the URL alone, with no network.
  static bool fetchEnabled = true;

  static void seed(String url, LinkMeta meta) => _cache[url] = meta;

  /// The link the composer should preview: the last one in the text.
  static String? extract(String text) {
    final Iterable<RegExpMatch> all = _pattern.allMatches(text);
    if (all.isEmpty) return null;
    String url = all.last.group(0)!;
    while (url.isNotEmpty && '.,;:!?)»'.contains(url[url.length - 1])) {
      url = url.substring(0, url.length - 1);
    }
    if (!url.contains('://') || url.length < 12) return null;
    return url;
  }

  static LinkMeta fallback(String url) {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null) {
      return LinkMeta(url: url, title: url, host: '');
    }
    final String host = uri.host.replaceFirst('www.', '');
    final List<String> parts = uri.pathSegments
        .where((String s) => s.isNotEmpty)
        .toList();
    final bool github = host == 'github.com' || host == 'gist.github.com';

    if (github && parts.length >= 2) {
      final String repo = '${parts[0]}/${parts[1].replaceAll('.git', '')}';
      final bool isRepo = parts.length == 2;
      return LinkMeta(
        url: url,
        title: isRepo ? repo : '${parts[0]}/${parts[1]}/…',
        host: host == 'gist.github.com' ? 'GitHub Gist' : 'GitHub',
        image: isRepo
            ? 'https://opengraph.githubassets.com/lumen/$repo'
            : null,
        description: isRepo ? 'مستودع على GitHub' : '',
        github: true,
      );
    }

    String title = host;
    if (parts.isNotEmpty) {
      final String last = Uri.decodeComponent(parts.last);
      final String clean = last
          .replaceAll(RegExp(r'[-_]+'), ' ')
          .replaceAll(RegExp(r'\.(html?|php|aspx?)$'), '')
          .trim();
      if (clean.length > 2) {
        title = clean[0].toUpperCase() + clean.substring(1);
      }
    }
    return LinkMeta(url: url, title: title, host: host, github: github);
  }

  /// Cached per URL. Never throws: a page that cannot be read keeps the card
  /// the URL alone provides.
  static Future<LinkMeta> resolve(String url) async {
    final LinkMeta? hit = _cache[url];
    if (hit != null) return hit;
    final LinkMeta base = fallback(url);
    if (!fetchEnabled) {
      _cache[url] = base;
      return base;
    }
    LinkMeta result = base;
    try {
      result = await _fetch(url, base).timeout(const Duration(seconds: 6));
    } catch (_) {
      result = base;
    }
    _cache[url] = result;
    return result;
  }

  static Future<LinkMeta> _fetch(String url, LinkMeta base) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4);
    try {
      final HttpClientRequest request = await client.getUrl(Uri.parse(url));
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'Mozilla/5.0 (Linux; Android 14) Lumen/0.1',
      );
      request.headers.set(HttpHeaders.acceptHeader, 'text/html,*/*');
      final HttpClientResponse response = await request.close();
      if (response.statusCode >= 400) return base;

      final StringBuffer buffer = StringBuffer();
      await for (final List<int> chunk in response) {
        buffer.write(utf8.decode(chunk, allowMalformed: true));
        if (buffer.length > 90000) break;
      }
      final String html = buffer.toString();

      final String? title =
          _meta(html, 'og:title') ??
          _meta(html, 'twitter:title') ??
          _tag(html, 'title');
      final String? image = _meta(html, 'og:image') ?? _meta(html, 'twitter:image');
      final String? description =
          _meta(html, 'og:description') ?? _meta(html, 'description');

      String? absoluteImage;
      if (image != null && image.isNotEmpty) {
        final Uri? parsed = Uri.tryParse(image);
        absoluteImage = parsed == null || !parsed.hasScheme
            ? Uri.parse(url).resolve(image).toString()
            : image;
      }

      return base.copyWith(
        title: title == null || title.trim().isEmpty ? null : _clean(title),
        image: absoluteImage,
        description: description == null ? null : _clean(description),
      );
    } finally {
      client.close(force: true);
    }
  }

  static String _clean(String value) {
    return value
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .trim();
  }

  static String? _meta(String html, String property) {
    final RegExp tag = RegExp(
      '<meta[^>]+(?:property|name)\\s*=\\s*["\']${RegExp.escape(property)}["\'][^>]*>',
      caseSensitive: false,
    );
    final RegExpMatch? match = tag.firstMatch(html);
    if (match == null) return null;
    final RegExpMatch? content = RegExp(
      'content\\s*=\\s*["\']([^"\']*)["\']',
      caseSensitive: false,
    ).firstMatch(match.group(0)!);
    return content?.group(1);
  }

  static String? _tag(String html, String name) {
    final RegExpMatch? match = RegExp(
      '<$name[^>]*>([^<]*)</$name>',
      caseSensitive: false,
    ).firstMatch(html);
    return match?.group(1);
  }
}
