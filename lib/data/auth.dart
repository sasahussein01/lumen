import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One account held on the device.
class AuthAccount {
  const AuthAccount({
    required this.email,
    required this.name,
    required this.provider,
    required this.createdAt,
    this.passwordHash = '',
    this.salt = '',
  });

  final String email;
  final String name;

  /// 'email' for an account made here, 'google' for one made through Google.
  final String provider;
  final DateTime createdAt;
  final String passwordHash;
  final String salt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'email': email,
    'name': name,
    'provider': provider,
    'createdAt': createdAt.toIso8601String(),
    'passwordHash': passwordHash,
    'salt': salt,
  };

  static AuthAccount fromJson(Map<String, dynamic> json) => AuthAccount(
    email: json['email'] as String? ?? '',
    name: json['name'] as String? ?? '',
    provider: json['provider'] as String? ?? 'email',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.now(),
    passwordHash: json['passwordHash'] as String? ?? '',
    salt: json['salt'] as String? ?? '',
  );

  AuthAccount copyWith({String? name}) => AuthAccount(
    email: email,
    name: name ?? this.name,
    provider: provider,
    createdAt: createdAt,
    passwordHash: passwordHash,
    salt: salt,
  );
}

class AuthResult {
  const AuthResult.ok(this.account) : error = null;
  const AuthResult.failed(this.error) : account = null;

  final AuthAccount? account;
  final String? error;

  bool get ok => account != null;
}

/// Accounts and the signed-in session, held on this device.
///
/// This is a local account system, not a server one: the password is never
/// stored, only a salted SHA-256 of it, the session is a flag on disk, and
/// deleting the account removes the record and the session together. It is real
/// enough to sign in, sign out and come back to your own profile, and it says
/// so plainly rather than pretending there is a backend behind it.
/// The one Gmail scope this app asks for: read, search, label, archive and
/// send, and nothing that can change the account itself.
const String kGmailScope = 'https://www.googleapis.com/auth/gmail.modify';

class AuthService {
  AuthService(this._prefs);

  final SharedPreferences _prefs;

  static const String _kAccounts = 'lumen.auth.accounts';
  static const String _kSession = 'lumen.auth.session';

  static Future<AuthService> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return AuthService(prefs);
  }

  List<AuthAccount> get accounts {
    final String? raw = _prefs.getString(_kAccounts);
    if (raw == null || raw.isEmpty) return <AuthAccount>[];
    try {
      final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((dynamic e) => AuthAccount.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return <AuthAccount>[];
    }
  }

  Future<void> _saveAccounts(List<AuthAccount> list) async {
    await _prefs.setString(
      _kAccounts,
      jsonEncode(list.map((AuthAccount a) => a.toJson()).toList()),
    );
  }

  AuthAccount? get current {
    final String? email = _prefs.getString(_kSession);
    if (email == null || email.isEmpty) return null;
    for (final AuthAccount a in accounts) {
      if (a.email.toLowerCase() == email.toLowerCase()) return a;
    }
    return null;
  }

  bool get signedIn => current != null;

  static String _hash(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  static String _newSalt() {
    final Random r = Random.secure();
    return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static bool looksLikeEmail(String email) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());

  Future<AuthResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final String mail = email.trim().toLowerCase();
    if (name.trim().isEmpty) {
      return const AuthResult.failed('اكتب اسمك الأول.');
    }
    if (!looksLikeEmail(mail)) {
      return const AuthResult.failed('الإيميل مش مظبوط.');
    }
    if (password.length < 8) {
      return const AuthResult.failed('كلمة السر لازم ٨ حروف على الأقل.');
    }
    final List<AuthAccount> list = accounts;
    if (list.any((AuthAccount a) => a.email.toLowerCase() == mail)) {
      return const AuthResult.failed('الإيميل ده معمول عليه حساب بالفعل.');
    }
    final String salt = _newSalt();
    final AuthAccount account = AuthAccount(
      email: mail,
      name: name.trim(),
      provider: 'email',
      createdAt: DateTime.now(),
      passwordHash: _hash(password, salt),
      salt: salt,
    );
    list.add(account);
    await _saveAccounts(list);
    await _prefs.setString(_kSession, mail);
    return AuthResult.ok(account);
  }

  Future<AuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final String mail = email.trim().toLowerCase();
    for (final AuthAccount a in accounts) {
      if (a.email.toLowerCase() != mail) continue;
      if (a.provider == 'google') {
        return const AuthResult.failed(
          'الحساب ده معمول بجوجل. دوس متابعة بجوجل.',
        );
      }
      if (_hash(password, a.salt) == a.passwordHash) {
        await _prefs.setString(_kSession, a.email);
        return AuthResult.ok(a);
      }
      return const AuthResult.failed('كلمة السر مش صح.');
    }
    return const AuthResult.failed('مفيش حساب بالإيميل ده.');
  }

  /// Signs in an account that came back from Google. There is no password to
  /// check here: the identity came from the Google sign-in result.
  /// Asks Google for the Gmail scope on top of the sign-in. Returns the
  /// access token, or null when he did not grant it. The token is short lived
  /// by design; the app asks again rather than keeping it forever.
  Future<String?> gmailAccess({required String clientId}) async {
    if (clientId.isEmpty) return null;
    try {
      final GoogleSignIn signIn = GoogleSignIn.instance;
      await signIn.initialize(serverClientId: clientId);
      final GoogleSignInAccount account = await signIn.authenticate();
      final GoogleSignInClientAuthorization authz = await account
          .authorizationClient
          .authorizeScopes(<String>[kGmailScope]);
      return authz.accessToken;
    } catch (_) {
      return null;
    }
  }

  Future<AuthResult> signInWithGoogle({
    required String email,
    required String name,
  }) async {
    final String mail = email.trim().toLowerCase();
    if (!looksLikeEmail(mail)) {
      return const AuthResult.failed('جوجل رجّع إيميل مش مظبوط.');
    }
    final List<AuthAccount> list = accounts;
    final int at = list.indexWhere(
      (AuthAccount a) => a.email.toLowerCase() == mail,
    );
    if (at >= 0) {
      await _prefs.setString(_kSession, list[at].email);
      return AuthResult.ok(list[at]);
    }
    final AuthAccount account = AuthAccount(
      email: mail,
      name: name.trim().isEmpty ? mail.split('@').first : name.trim(),
      provider: 'google',
      createdAt: DateTime.now(),
    );
    list.add(account);
    await _saveAccounts(list);
    await _prefs.setString(_kSession, mail);
    return AuthResult.ok(account);
  }

  Future<void> rename(String name) async {
    final AuthAccount? me = current;
    if (me == null || name.trim().isEmpty) return;
    final List<AuthAccount> list = accounts;
    final int at = list.indexWhere((AuthAccount a) => a.email == me.email);
    if (at < 0) return;
    list[at] = list[at].copyWith(name: name.trim());
    await _saveAccounts(list);
  }

  Future<void> signOut() async {
    await _prefs.remove(_kSession);
  }

  /// Removes the account and the session. Everything the app stored on this
  /// device for that account goes with it, which is what "delete" has to mean.
  Future<void> deleteAccount() async {
    final AuthAccount? me = current;
    if (me == null) return;
    final List<AuthAccount> list = accounts
      ..removeWhere((AuthAccount a) => a.email == me.email);
    await _saveAccounts(list);
    await _prefs.remove(_kSession);
  }
}
