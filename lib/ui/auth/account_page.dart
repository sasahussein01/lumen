import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/auth.dart';

/// Account settings, in the same language as the sign-in screen: a back
/// chevron and a title, labelled fields on white, one terracotta save button,
/// and the destructive row last where it belongs.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key, required this.auth, this.onDeleted});

  final AuthService auth;
  final VoidCallback? onDeleted;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  late final TextEditingController _name = TextEditingController(
    text: widget.auth.current?.name ?? '',
  );
  bool _saved = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.auth.rename(_name.text);
    if (!mounted) return;
    setState(() => _saved = true);
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (mounted) setState(() => _saved = false);
  }

  Future<void> _delete() async {
    final L10n l = L10nScope.of(context);
    final bool? yes = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? Palette.surface
            : Palette.surfaceLight,
        title: Text(l.accountDelete, style: appText(size: 17, weight: FontWeight.w600)),
        content: Text(
          l.accountDeleteBody,
          style: appText(size: 14, height: 1.6),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              l.accountDelete,
              style: appText(size: 14, weight: FontWeight.w600, color: const Color(0xFFB3402B)),
            ),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await widget.auth.deleteAccount();
    if (!mounted) return;
    widget.onDeleted?.call();
    Navigator.of(context).maybePop();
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
    final AuthAccount? me = widget.auth.current;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SizedBox(
              height: 56,
              child: Row(
                children: <Widget>[
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(
                      l.arabic
                          ? Icons.chevron_left_rounded
                          : Icons.chevron_right_rounded,
                      color: ink,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      l.accountTitle,
                      style: appText(size: 16, weight: FontWeight.w600, color: ink),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 30),
                children: <Widget>[
                  Text(
                    l.accountHeading,
                    style: appSerif(size: 28, height: 1.25, color: ink),
                  ),
                  const SizedBox(height: 18),
                  _Label(text: l.authName, muted: muted),
                  _Input(
                    controller: _name,
                    card: card,
                    ink: ink,
                    muted: muted,
                    accent: accent,
                  ),
                  const SizedBox(height: 14),
                  _Label(text: l.authEmail, muted: muted),
                  _Input(
                    controller: TextEditingController(text: me?.email ?? ''),
                    card: card,
                    ink: ink,
                    muted: muted,
                    accent: accent,
                    readOnly: true,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    me?.provider == 'google'
                        ? l.accountViaGoogle
                        : l.accountLocalOnly,
                    style: appText(size: 12, color: muted, height: 1.5),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      onPressed: _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        _saved ? l.accountSaved : l.save,
                        style: appText(
                          size: 15.5,
                          weight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 34),
                  Divider(color: muted.withValues(alpha: 0.4)),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: _delete,
                    title: Text(
                      l.accountDelete,
                      style: appText(
                        size: 15,
                        weight: FontWeight.w600,
                        color: const Color(0xFFB3402B),
                      ),
                    ),
                    subtitle: Text(
                      l.accountDeleteBody,
                      style: appText(size: 12.5, color: muted, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text, required this.muted});

  final String text;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 7),
      child: Text(
        text,
        style: appText(size: 12.5, weight: FontWeight.w600, color: muted),
      ),
    );
  }
}

class _Input extends StatelessWidget {
  const _Input({
    required this.controller,
    required this.card,
    required this.ink,
    required this.muted,
    required this.accent,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final Color card;
  final Color ink;
  final Color muted;
  final Color accent;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      cursorColor: accent,
      style: appText(size: 15.5, color: ink),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: card,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: muted.withValues(alpha: 0.55)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent, width: 1.4),
        ),
      ),
    );
  }
}
