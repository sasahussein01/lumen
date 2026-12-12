import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The accounts Lumen is allowed to act for. Tokens live in the platform
/// keystore, never in shared preferences, never in a chat, never in a log, and
/// never in the repository.
class LinkStore {
  LinkStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(aOptions: AndroidOptions());

  final FlutterSecureStorage _storage;

  static const String _kGithub = 'lumen.github.token';
  static const String _kGithubLogin = 'lumen.github.login';
  static const String _kGoogle = 'lumen.google.email';
  static const String _kGoogleAt = 'lumen.google.linked_at';
  static const String _kGithubAt = 'lumen.github.linked_at';
  static const String _kGoogleToken = 'lumen.google.access_token';

  /// A keystore that is missing or unhappy must never take the app down, so
  /// every read and write goes through here and a failure reads as "no link".
  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(String key, String value) async {
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {
      // Nothing to do: the row stays unlinked rather than pretending.
    }
  }

  Future<void> _delete(String key) async {
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }

  Future<String?> get githubToken => _read(_kGithub);
  Future<String?> get githubLogin => _read(_kGithubLogin);
  Future<String?> get googleEmail => _read(_kGoogle);
  Future<String?> get googleLinkedAt => _read(_kGoogleAt);

  /// The Gmail access token, kept only while it is fresh enough to use.
  Future<String?> get googleAccessToken => _read(_kGoogleToken);

  Future<void> saveGoogleToken(String token) => _write(_kGoogleToken, token);

  Future<void> clearGoogleToken() => _delete(_kGoogleToken);
  Future<String?> get githubLinkedAt => _read(_kGithubAt);

  Future<void> saveGoogle(String email) async {
    await _write(_kGoogle, email);
    await _write(_kGoogleAt, DateTime.now().toIso8601String());
  }

  Future<void> clearGoogle() async {
    await _delete(_kGoogle);
    await _delete(_kGoogleAt);
    await _delete(_kGoogleToken);
  }

  Future<void> saveGithub({
    required String token,
    required String login,
  }) async {
    await _write(_kGithub, token);
    await _write(_kGithubLogin, login);
    await _write(_kGithubAt, DateTime.now().toIso8601String());
  }

  Future<void> clearGithub() async {
    await _delete(_kGithub);
    await _delete(_kGithubLogin);
    await _delete(_kGithubAt);
  }

  /// Checks a token against GitHub before it is kept, so a wrong paste fails
  /// here instead of inside a chat answer. Returns the login name, or null.
  static Future<String?> verifyGithub(String token) async {
    final String clean = token.trim();
    if (clean.isEmpty) return null;
    final HttpClient client = HttpClient();
    try {
      final HttpClientRequest req = await client.getUrl(
        Uri.parse('https://api.github.com/user'),
      );
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $clean')
        ..set(HttpHeaders.acceptHeader, 'application/vnd.github+json')
        ..set(HttpHeaders.userAgentHeader, 'Lumen');
      final HttpClientResponse res = await req.close();
      final String body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) return null;
      final Map<String, dynamic> json =
          jsonDecode(body) as Map<String, dynamic>;
      final String login = json['login'] as String? ?? '';
      return login.isEmpty ? null : login;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
