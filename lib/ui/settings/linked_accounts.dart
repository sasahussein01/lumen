import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/github_device.dart';
import 'device_sheet.dart';
import '../../data/links.dart';

/// The two account rows in settings, drawn with the real marks and telling him
/// at a glance whether an account is linked.
class LinkedAccounts extends StatefulWidget {
  const LinkedAccounts({super.key, required this.store, this.onGoogle});

  final LinkStore store;
  final Future<void> Function()? onGoogle;

  @override
  State<LinkedAccounts> createState() => _LinkedAccountsState();
}

class _LinkedAccountsState extends State<LinkedAccounts> {
  final TextEditingController _token = TextEditingController();
  String? _google;
  String? _github;
  String? _googleAt;
  String? _githubAt;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final String? google = await widget.store.googleEmail;
    final String? github = await widget.store.githubLogin;
    final String? googleAt = await widget.store.googleLinkedAt;
    final String? githubAt = await widget.store.githubLinkedAt;
    if (!mounted) return;
    setState(() {
      _google = google;
      _github = github;
      _googleAt = googleAt;
      _githubAt = githubAt;
    });
  }

  Future<void> _linkGoogle() async {
    HapticFeedback.selectionClick();
    final L10n l = L10nScope.of(context);
    final bool ok = await _consent(l) ?? false;
    if (!ok || !mounted) return;
    if (widget.onGoogle != null) {
      await widget.onGoogle!();
      await _load();
    }
  }

  /// One honest line before the account picker: mail content goes to the model
  /// provider he chose, because that is what linking is for.
  Future<bool?> _consent(L10n l) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (BuildContext sheetContext) {
        return Material(
          color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: dim.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      Image.asset(
                        'assets/brand/gmail.png',
                        height: 19,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l.googleConsentTitle,
                          style: appSerif(size: 18, color: ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l.googleConsentBody,
                    style: appText(size: 13.5, color: dim, height: 1.65),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: primaryFill(
                          accentColorOf(AccentChoice.sand, dark: dark),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () => Navigator.of(sheetContext).pop(true),
                      child: Text(
                        l.continueLabel,
                        style: appText(
                          size: 15,
                          weight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                    child: Text(
                      l.cancel,
                      style: appText(size: 13, color: dim),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _unlinkGoogle() async {
    HapticFeedback.selectionClick();
    await widget.store.clearGoogle();
    await _load();
  }

  Future<void> _unlinkGithub() async {
    HapticFeedback.selectionClick();
    await widget.store.clearGithub();
    await _load();
  }

  Future<void> _linkGithub() async {
    final L10n l = L10nScope.of(context);
    final String? login = await _deviceFlow(l);
    if (login != null) {
      await _load();
      return;
    }
    if (!mounted) return;
    await _linkGithubWithToken();
  }

  /// The real device flow: GitHub gives a short code, he approves it on
  /// github.com, and the token comes back to the phone. No secret in the APK.
  Future<String?> _deviceFlow(L10n l) async {
    GithubCode code;
    try {
      code = await GithubDevice.requestCode();
    } catch (_) {
      return null; // no network: the paste route is still there
    }
    if (!mounted) return null;
    final String? result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (BuildContext sheetContext) {
        return DeviceSheet(code: code, l: l);
      },
    );
    if (result == null || !mounted) return null;
    await widget.store.saveGithub(token: result, login: await _loginFor(result) ?? '');
    return result;
  }

  Future<String?> _loginFor(String token) => LinkStore.verifyGithub(token);

  Future<void> _linkGithubWithToken() async {
    final L10n l = L10nScope.of(context);
    _token.clear();
    setState(() => _error = null);
    final bool? go = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (BuildContext sheetContext) {
        final bool dark = Theme.of(sheetContext).brightness == Brightness.dark;
        final Color card = dark ? Palette.surface : Palette.surfaceLight;
        final Color ink = dark ? Palette.text : Palette.textLight;
        final Color dim = dark ? Palette.textDim : Palette.textDimLight;
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Material(
            color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: dim.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Image.asset(
                          'assets/brand/github.png',
                          width: 22,
                          height: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l.linkGithub,
                            style: appSerif(size: 18, color: ink),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l.linkGithubBody,
                      style: appText(size: 13, color: dim, height: 1.6),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _token,
                      style: appText(size: 14, color: ink),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: card,
                        hintText: l.githubTokenHint,
                        hintStyle: appText(size: 13, color: dim),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          _error!,
                          style: appText(
                            size: 12.5,
                            color: Theme.of(sheetContext).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryFill(
                            accentColorOf(
                              AccentChoice.sand,
                              dark: dark,
                            ),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: () => Navigator.of(sheetContext).pop(true),
                        child: Text(
                          l.linkAction,
                          style: appText(
                            size: 15,
                            weight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    if (go != true || !mounted) return;
    setState(() => _busy = true);
    final String? login = await LinkStore.verifyGithub(_token.text);
    if (!mounted) return;
    if (login == null) {
      setState(() {
        _busy = false;
        _error = l.githubTokenBad;
      });
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l.githubTokenBad)));
      }
      return;
    }
    await widget.store.saveGithub(token: _token.text.trim(), login: login);
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

    Widget row({
      required Widget leading,
      required String label,
      required String body,
      required String state,
      required String scope,
      required VoidCallback onTap,
      VoidCallback? onUnlink,
      bool linked = false,
      String? since,
    }) {
      return InkWell(
        onTap: _busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 28,
                height: 28,
                child: Center(child: leading),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      label,
                      style: appText(
                        size: 15,
                        weight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      body,
                      style: appText(size: 12.5, color: dim, height: 1.5),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: linked ? accent : dim,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            since == null || since.isEmpty
                                ? state
                                : '$state · $since',
                            style: appText(
                              size: 12.5,
                              weight: linked
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: linked ? ink : dim,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (linked && onUnlink != null)
                          TextButton(
                            onPressed: onUnlink,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 28),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            child: Text(
                              l.unlinkAction,
                              style: appText(size: 12.5, color: dim),
                            ),
                          )
                        else
                          Icon(
                            Icons.chevron_left_rounded,
                            size: 20,
                            color: dim,
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      scope,
                      style: appText(
                        size: 11.5,
                        color: dim.withValues(alpha: 0.9),
                        height: 1.45,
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

    return Container(
      decoration: BoxDecoration(
        color: dark ? Palette.surfaceAlt : Colors.transparent,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
      children: <Widget>[
        row(
          leading: Image.asset(
            'assets/brand/gmail.png',
            height: 19,
            fit: BoxFit.contain,
          ),
          label: l.linkGoogle,
          body: l.googleRowBody,
          state: _google ?? l.notLinked,
          scope: l.googleScopeLine,
          linked: _google != null,
          since: _sinceLabel(_googleAt),
          onTap: _linkGoogle,
          onUnlink: _unlinkGoogle,
        ),
        Divider(
          height: 1,
          indent: 20,
          endIndent: 20,
          color: dim.withValues(alpha: 0.14),
        ),
        row(
          leading: Image.asset(
            dark ? 'assets/brand/github-light.png' : 'assets/brand/github.png',
            width: 20,
            height: 20,
          ),
          label: l.linkGithub,
          body: l.githubRowBody,
          state: _github ?? l.notLinked,
          scope: l.githubScopeLine,
          linked: _github != null,
          since: _sinceLabel(_githubAt),
          onTap: _linkGithub,
          onUnlink: _unlinkGithub,
        ),
      ],
      ),
    );
  }
}

extension on _LinkedAccountsState {
  /// "متربط من 12 ديسمبر" without pulling in a date library.
  String? _sinceLabel(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    final DateTime? when = DateTime.tryParse(iso);
    if (when == null) return null;
    const List<String> months = <String>[
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${months[when.month - 1]} ${when.day}';
  }
}
