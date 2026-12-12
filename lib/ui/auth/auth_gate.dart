import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/auth.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'auth_page.dart';

/// The first screen after the welcome pages: one clear way in with Google, one
/// clear way past it, and never a dead end. His chats are already on the
/// device, so this screen decides nothing about them.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.state, this.auth});

  final AppState state;
  final AuthService? auth;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _busy = false;
  AuthService? _auth;

  Future<AuthService> get _service async =>
      _auth ??= await AuthService.load();

  Future<void> _signIn() async {
    HapticFeedback.selectionClick();
    setState(() => _busy = true);
    final AuthService service = await _service;
    if (!mounted) return;
    final NavigatorState navigator = Navigator.of(context);
    await navigator.push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => Scaffold(
          body: AuthPage(
            auth: service,
            onSignedIn: (AuthAccount account) async {
              await widget.state.completeAuth();
              navigator.maybePop();
            },
          ),
        ),
      ),
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _withoutAccount() async {
    HapticFeedback.selectionClick();
    await widget.state.completeAuth();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color page = dark ? Palette.bg : Palette.bgLight;
    final Color card = dark ? Palette.surface : Palette.surfaceLight;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

    return Scaffold(
      backgroundColor: page,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(child: AppMark(size: 44, accent: accent)),
                  const SizedBox(height: 26),
                  Text(
                    l.authGateTitle,
                    textAlign: TextAlign.center,
                    style: appSerif(size: 26, color: ink, height: 1.25),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l.authGateBody,
                    textAlign: TextAlign.center,
                    style: appText(size: 14, color: dim, height: 1.6),
                  ),
                  const SizedBox(height: 30),
                  _AuthButton(
                    label: l.authGoogle,
                    icon: Icons.account_circle_outlined,
                    filled: true,
                    accent: primaryFill(accent),
                    card: card,
                    ink: ink,
                    busy: _busy,
                    onTap: _busy ? null : _signIn,
                  ),
                  const SizedBox(height: 10),
                  _AuthButton(
                    label: l.authWithout,
                    icon: Icons.arrow_forward_rounded,
                    filled: false,
                    accent: accent,
                    card: card,
                    ink: ink,
                    onTap: _busy ? null : _withoutAccount,
                  ),

                  const SizedBox(height: 18),
                  Text(
                    l.authWithoutNote,
                    textAlign: TextAlign.center,
                    style: appText(size: 12.5, color: dim, height: 1.5),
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

class _AuthButton extends StatelessWidget {
  const _AuthButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.accent,
    required this.card,
    required this.ink,
    required this.onTap,
    this.busy = false,
  });

  final String label;
  final IconData icon;
  final bool filled;
  final Color accent;
  final Color card;
  final Color ink;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? accent : card,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (busy)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: filled ? Colors.white : accent,
                  ),
                )
              else
                Icon(
                  icon,
                  size: 20,
                  color: filled ? Colors.white : accent,
                ),
              const SizedBox(width: 10),
              Text(
                label,
                style: appText(
                  size: 15,
                  weight: FontWeight.w600,
                  color: filled ? Colors.white : ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
