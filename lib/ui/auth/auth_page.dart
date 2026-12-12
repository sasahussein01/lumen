import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/auth.dart';
import '../widgets/common.dart';
import 'account_page.dart';

/// The Google client id for this build, supplied at build time by the Android
/// workflow:
///   flutter build apk --release --dart-define=GOOGLE_CLIENT_ID=xxxx.apps.googleusercontent.com
///
/// It is the *web* client id. Android takes it as `serverClientId`, which is
/// what tells Credential Manager to hand back an id token for this package and
/// signing certificate. A client id is not a secret (it ships inside every web
/// app that uses one); the client secret is, and this flow never needs it.
///
/// When the define is empty the Google button says so plainly instead of
/// failing in a way that looks like a bug.
const String kGoogleClientId = String.fromEnvironment('GOOGLE_CLIENT_ID');

/// Sign in and sign up, in the Claude language: cream page, a serif headline,
/// white fields, one terracotta button for the main action, then the other
/// ways in below a divider.
class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    required this.auth,
    this.onSignedIn,
    this.startOnSignUp = false,
  });

  final AuthService auth;
  final ValueChanged<AuthAccount>? onSignedIn;
  final bool startOnSignUp;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  late bool _signUp = widget.startOnSignUp;
  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  String? _error;
  bool _busy = false;

  /// `initialize` is once per process, not once per tap.
  static bool _googleInitialized = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final AuthResult result = _signUp
        ? await widget.auth.signUp(
            name: _name.text,
            email: _email.text,
            password: _password.text,
          )
        : await widget.auth.signIn(
            email: _email.text,
            password: _password.text,
          );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = result.error;
    });
    if (result.ok) widget.onSignedIn?.call(result.account!);
  }

  Future<void> _google() async {
    if (kGoogleClientId.isEmpty) {
      setState(() {
        _error =
            'جوجل مش متظبط في النسخة دي. محتاج GOOGLE_CLIENT_ID وقت البناء.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final GoogleSignIn signIn = GoogleSignIn.instance;
      if (!_googleInitialized) {
        // The web client id as serverClientId: on Android this is what makes
        // Credential Manager return an id token for this package and signing
        // certificate. There is no Android client id to pass here.
        await signIn.initialize(serverClientId: kGoogleClientId);
        _googleInitialized = true;
      }
      final GoogleSignInAccount account = await signIn.authenticate();
      final String? idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        // The account came back but Google issued no token, which is what a
        // package or signing-certificate mismatch on the server looks like.
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = 'جوجل رجّع الحساب من غير توكن. محتاج Android client '
              'بالـ package والـ SHA-1 بتاع التوقيع.';
        });
        return;
      }
      debugPrint('lumen google: id token received, ${idToken.length} chars');
      final AuthResult result = await widget.auth.signInWithGoogle(
        email: account.email,
        name: account.displayName ?? '',
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = result.error;
      });
      if (result.ok) widget.onSignedIn?.call(result.account!);
    } on GoogleSignInException catch (e) {
      // The code is the whole diagnosis: clientConfigurationError means the
      // package, the signing SHA-1 or the client id does not match the server.
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'جوجل مرحّبش الدخول (${e.code.name})'
            '${e.description == null ? '' : ': ${e.description}'}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'جوجل مرحّبش الدخول: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color bg = dark ? Palette.bg : Palette.bgLight;
    final Color card = dark ? Palette.surface : Palette.surfaceLight;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color muted = dark ? Palette.textDim : Palette.textFaintLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const SizedBox(height: 34),
                  // The mark sits above the headline, the way the reference
                  // signs in: brand first, then the words.
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppMark(size: 64, accent: accent),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    _signUp ? l.authWelcome : l.authWelcomeBack,
                    style: appSerif(size: 34, height: 1.22, color: ink),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _signUp ? l.authSub : l.authSubBack,
                    style: appText(size: 14.5, color: muted, height: 1.6),
                  ),
                  const SizedBox(height: 26),
                  if (_signUp) ...<Widget>[
                    _Field(
                      controller: _name,
                      label: l.authName,
                      hint: 'مصطفى',
                      card: card,
                      ink: ink,
                      muted: muted,
                      accent: accent,
                    ),
                    const SizedBox(height: 12),
                  ],
                  _Field(
                    controller: _email,
                    label: l.authEmail,
                    hint: 'you@example.com',
                    card: card,
                    ink: ink,
                    muted: muted,
                    accent: accent,
                    keyboard: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    controller: _password,
                    label: l.authPassword,
                    hint: '••••••••',
                    card: card,
                    ink: ink,
                    muted: muted,
                    accent: accent,
                    obscure: true,
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: appText(size: 13, color: const Color(0xFFB3402B)),
                      ),
                    ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: appText(
                          size: 16,
                          weight: FontWeight.w600,
                        ),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _signUp ? l.authCreate : l.authSignIn,
                              style: appText(
                                size: 16,
                                weight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _OrDivider(color: muted),
                  const SizedBox(height: 18),
                  _AltButton(
                    label: l.authGoogle,
                    card: card,
                    ink: ink,
                    border: muted,
                    onTap: _busy ? null : _google,
                    leading: Image.asset(
                      'assets/brand/google-g.png',
                      width: 18,
                      height: 18,
                    ),
                  ),
                  if (Platform.isIOS) ...<Widget>[
                    const SizedBox(height: 12),
                    _AltButton(
                      label: l.authApple,
                      card: const Color(0xFF1B1B1A),
                      ink: const Color(0xFFF7F5F0),
                      border: const Color(0xFF1B1B1A),
                      onTap: _busy ? null : () => setState(() => _error = l.authAppleLater),
                      leading: Icon(
                        Icons.apple,
                        size: 20,
                        color: const Color(0xFFF7F5F0),
                      ),
                    ),
                  ],
                  const SizedBox(height: 26),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _signUp = !_signUp;
                            _error = null;
                          }),
                    child: Text(
                      _signUp ? l.authHaveAccount : l.authNoAccount,
                      style: appText(size: 13.5, color: accent),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    required this.hint,
    required this.card,
    required this.ink,
    required this.muted,
    required this.accent,
    this.obscure = false,
    this.keyboard,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final Color card;
  final Color ink;
  final Color muted;
  final Color accent;
  final bool obscure;
  final TextInputType? keyboard;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 7),
          child: Text(
            label,
            style: appText(size: 12.5, weight: FontWeight.w600, color: muted),
          ),
        ),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboard,
          cursorColor: accent,
          style: appText(size: 15.5, color: ink),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: card,
            hintText: hint,
            hintStyle: appText(size: 15, color: muted),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: muted.withValues(alpha: 0.55)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: accent, width: 1.4),
            ),
          ),
        ),
      ],
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    return Row(
      children: <Widget>[
        Expanded(child: Divider(color: color.withValues(alpha: 0.5))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(l.authOr, style: appText(size: 12.5, color: color)),
        ),
        Expanded(child: Divider(color: color.withValues(alpha: 0.5))),
      ],
    );
  }
}

class _AltButton extends StatelessWidget {
  const _AltButton({
    required this.label,
    required this.card,
    required this.ink,
    required this.border,
    required this.leading,
    this.onTap,
  });

  final String label;
  final Color card;
  final Color ink;
  final Color border;
  final Widget leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: card,
          side: BorderSide(color: border.withValues(alpha: 0.6)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            leading,
            const SizedBox(width: 10),
            Text(
              label,
              style: appText(size: 15, weight: FontWeight.w600, color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the account page for a signed-in user.
Future<void> openAccount(
  BuildContext context,
  AuthService auth, {
  VoidCallback? onDeleted,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext context) =>
          AccountPage(auth: auth, onDeleted: onDeleted),
    ),
  );
}
