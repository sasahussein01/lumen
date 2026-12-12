import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The GitHub device flow: the phone shows a short code, he types it on
/// github.com, and the app collects the token. No client secret is involved and
/// nothing secret ships inside the APK.
class GithubDevice {
  static const String clientId = 'Ov23liX0NY3iz4U0N22W';
  static const String scope = 'repo';

  /// What GitHub hands back when a code is requested.
  static GithubCode parseCode(String body) {
    final Map<String, dynamic> json =
        jsonDecode(body) as Map<String, dynamic>;
    return GithubCode(
      deviceCode: json['device_code'] as String? ?? '',
      userCode: json['user_code'] as String? ?? '',
      uri: json['verification_uri'] as String? ?? 'https://github.com/login/device',
      interval: (json['interval'] as num?)?.toInt() ?? 5,
      expiresIn: (json['expires_in'] as num?)?.toInt() ?? 900,
    );
  }

  /// One poll result: either a token, or a reason to keep waiting.
  static GithubPoll parsePoll(String body) {
    final Map<String, dynamic> json =
        jsonDecode(body) as Map<String, dynamic>;
    final String? token = json['access_token'] as String?;
    if (token != null && token.isNotEmpty) {
      return GithubPoll(
        token: token,
        refreshToken: json['refresh_token'] as String?,
        expiresIn: (json['expires_in'] as num?)?.toInt(),
        scope: json['scope'] as String?,
      );
    }
    return GithubPoll(error: json['error'] as String? ?? 'unknown');
  }

  static Future<GithubCode> requestCode() async {
    final String body = await _post(<String, String>{
      'client_id': clientId,
      'scope': scope,
    }, 'https://github.com/login/device/code');
    return parseCode(body);
  }

  /// Polls until GitHub hands over a token, he denies it, or the code expires.
  /// Honours the interval GitHub asks for, including slow_down.
  static Future<GithubPoll> waitForToken(
    GithubCode code, {
    Duration? limit,
  }) async {
    final DateTime deadline =
        DateTime.now().add(limit ?? Duration(seconds: code.expiresIn));
    Duration wait = Duration(seconds: code.interval);
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(wait);
      final String body = await _post(<String, String>{
        'client_id': clientId,
        'device_code': code.deviceCode,
        'grant_type': 'urn:ietf:params:oauth:grant-type:device_code',
      }, 'https://github.com/login/oauth/access_token');
      final GithubPoll poll = parsePoll(body);
      if (poll.token != null) return poll;
      switch (poll.error) {
        case 'authorization_pending':
          continue;
        case 'slow_down':
          wait += const Duration(seconds: 5);
          continue;
        case 'expired_token':
        case 'access_denied':
        case 'device_flow_disabled':
          return poll;
        default:
          return poll;
      }
    }
    return const GithubPoll(error: 'expired_token');
  }

  /// Only used when GitHub issues an expiring token; a plain OAuth app token
  /// stays valid until it is revoked.
  static Future<GithubPoll> refresh(String refreshToken) async {
    final String body = await _post(<String, String>{
      'client_id': clientId,
      'grant_type': 'refresh_token',
      'refresh_token': refreshToken,
    }, 'https://github.com/login/oauth/access_token');
    return parsePoll(body);
  }

  static Future<String> _post(
    Map<String, String> fields,
    String url,
  ) async {
    final HttpClient client = HttpClient();
    try {
      final HttpClientRequest req = await client.postUrl(Uri.parse(url));
      req.headers
        ..contentType = ContentType(
          'application',
          'x-www-form-urlencoded',
          charset: 'utf-8',
        )
        ..set(HttpHeaders.acceptHeader, 'application/json')
        ..set(HttpHeaders.userAgentHeader, 'Lumen');
      req.write(
        fields.entries
            .map(
              (MapEntry<String, String> e) =>
                  '${Uri.encodeQueryComponent(e.key)}='
                  '${Uri.encodeQueryComponent(e.value)}',
            )
            .join('&'),
      );
      final HttpClientResponse res = await req.close();
      return await res.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }
}

class GithubCode {
  const GithubCode({
    required this.deviceCode,
    required this.userCode,
    required this.uri,
    required this.interval,
    required this.expiresIn,
  });

  final String deviceCode;
  final String userCode;
  final String uri;
  final int interval;
  final int expiresIn;
}

class GithubPoll {
  const GithubPoll({
    this.token,
    this.refreshToken,
    this.expiresIn,
    this.scope,
    this.error,
  });

  final String? token;
  final String? refreshToken;
  final int? expiresIn;
  final String? scope;
  final String? error;

  bool get ok => token != null;
}
