import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The page the browser has open, as text the model can read. It is filled by
/// the browser page itself, so the model never guesses what is on screen.
class WebReader {
  WebReader._();

  static final WebReader instance = WebReader._();

  String url = '';
  String title = '';
  String text = '';

  bool get hasPage => text.trim().isNotEmpty;

  /// What the model is told: where it is, and the words on the page, clipped so
  /// a long article does not swallow the whole context.
  String describe() {
    if (!hasPage) return 'فشل: مفيش صفحة مفتوحة في المتصفح.';
    final String body = text.trim();
    final String clipped = body.length > 4000
        ? '${body.substring(0, 4000)}…'
        : body;
    return 'الصفحة: ${title.isEmpty ? url : title}\n$url\n\n$clipped';
  }
}

/// One login he saved inside Lumen. Kept in the phone's own encrypted storage,
/// not in a file, and never sent anywhere.
class SavedLogin {
  SavedLogin({required this.host, required this.username, required this.password});

  final String host;
  final String username;
  final String password;
}

/// Logins per site, in the platform's secure storage.
class SavedLogins {
  SavedLogins._();

  static final SavedLogins instance = SavedLogins._();

  static const FlutterSecureStorage _store = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  static String _key(String host) => 'lumen.login.${host.toLowerCase()}';

  /// Test-only stand-in, so a frame can show a full list without the phone's
  /// keystore. Never set in the app.
  List<SavedLogin>? _debug;

  void debugSet(List<SavedLogin> logins) => _debug = logins;

  Future<List<String>> hosts() async {
    if (_debug != null) {
      return _debug!.map((SavedLogin l) => l.host).toList();
    }
    final Map<String, String> all = await _store.readAll();
    return all.keys
        .where((String k) => k.startsWith('lumen.login.'))
        .map((String k) => k.substring('lumen.login.'.length))
        .toList();
  }

  Future<SavedLogin?> get(String host) async {
    if (_debug != null) {
      for (final SavedLogin l in _debug!) {
        if (l.host.toLowerCase() == host.toLowerCase()) return l;
      }
      return null;
    }
    final String? raw = await _store.read(key: _key(host));
    if (raw == null || raw.isEmpty) return null;
    try {
      final Map<String, dynamic> d = jsonDecode(raw) as Map<String, dynamic>;
      return SavedLogin(
        host: host,
        username: d['u'] as String? ?? '',
        password: d['p'] as String? ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(SavedLogin login) async {
    await _store.write(
      key: _key(login.host),
      value: jsonEncode(<String, String>{
        'u': login.username,
        'p': login.password,
      }),
    );
  }

  Future<void> remove(String host) async {
    await _store.delete(key: _key(host));
  }

  /// The script that puts a login into the page. It looks for the usual field
  /// names and types, and dispatches the events frameworks listen for, because
  /// setting `.value` alone does nothing on most modern sign-in forms.
  static String fillScript(SavedLogin login) {
    final String u = jsonEncode(login.username);
    final String p = jsonEncode(login.password);
    return '''
(function(){
  function pick(sel){ for (var i=0;i<sel.length;i++){ var e=document.querySelector(sel[i]); if(e) return e; } return null; }
  var user = pick(['input[type=email]','input[name*=user i]','input[name*=email i]','input[id*=user i]','input[type=text]']);
  var pass = pick(['input[type=password]']);
  function set(el, v){
    if(!el) return false;
    el.focus(); el.value = v;
    el.dispatchEvent(new Event('input', {bubbles:true}));
    el.dispatchEvent(new Event('change', {bubbles:true}));
    return true;
  }
  var a = set(user, $u); var b = set(pass, $p);
  return (a||b) ? 'filled' : 'no-fields';
})();
''';
  }

  static bool get supported => Platform.isAndroid || Platform.isIOS;
}
