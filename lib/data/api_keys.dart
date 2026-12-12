import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// One API key the agent picked up from a site while it was working.
class ApiKeyEntry {
  const ApiKeyEntry({
    required this.host,
    required this.label,
    required this.key,
  });

  final String host;
  final String label;
  final String key;

  /// What is allowed to leave the app: the last four characters, never the key.
  String get masked {
    if (key.length <= 4) return '••••';
    return '••••${key.substring(key.length - 4)}';
  }

  bool get looksLikeGemini =>
      host.contains('google') || host.contains('gemini') || key.startsWith('AIza');
}

/// Keys kept in the phone's own encrypted storage, one per site. They are never
/// written to a file, never shown in the chat and never leave the phone.
class ApiKeys {
  ApiKeys._();

  static final ApiKeys instance = ApiKeys._();

  static const FlutterSecureStorage _store = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  static String _key(String host) => 'lumen.apikey.${host.toLowerCase()}';

  /// Test-only stand-in so a frame does not need the keystore.
  List<ApiKeyEntry>? _debug;

  void debugSet(List<ApiKeyEntry> entries) => _debug = entries;

  Future<List<ApiKeyEntry>> list() async {
    if (_debug != null) return List<ApiKeyEntry>.of(_debug!);
    try {
      final Map<String, String> all = await _store.readAll();
      final List<ApiKeyEntry> out = <ApiKeyEntry>[];
      for (final MapEntry<String, String> e in all.entries) {
        if (!e.key.startsWith('lumen.apikey.')) continue;
        final List<String> parts = e.value.split('\n');
        out.add(
          ApiKeyEntry(
            host: e.key.substring('lumen.apikey.'.length),
            label: parts.length > 1 ? parts[0] : '',
            key: parts.last,
          ),
        );
      }
      out.sort((ApiKeyEntry a, ApiKeyEntry b) => a.host.compareTo(b.host));
      return out;
    } catch (_) {
      return <ApiKeyEntry>[];
    }
  }

  Future<ApiKeyEntry> save({
    required String host,
    required String key,
    String label = '',
  }) async {
    final ApiKeyEntry entry = ApiKeyEntry(host: host, label: label, key: key);
    try {
      await _store.write(
        key: _key(host),
        value: '$label\n$key',
      );
    } catch (_) {}
    return entry;
  }

  Future<void> remove(String host) async {
    try {
      await _store.delete(key: _key(host));
    } catch (_) {}
  }
}
