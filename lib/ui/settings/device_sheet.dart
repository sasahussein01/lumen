import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/github_device.dart';

/// Shows the short code, opens github.com for him, and polls until GitHub hands
/// over a token. Pops with the token, or with null when it did not happen.
class DeviceSheet extends StatefulWidget {
  const DeviceSheet({
    super.key,
    required this.code,
    required this.l,
    this.poll = true,
  });

  final GithubCode code;
  final L10n l;

  /// Off in a render test, so no real network call is started.
  final bool poll;

  @override
  State<DeviceSheet> createState() => _DeviceSheetState();
}

class _DeviceSheetState extends State<DeviceSheet> {
  String? _error;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    if (widget.poll) _poll();
  }

  Future<void> _poll() async {
    final GithubPoll poll = await GithubDevice.waitForToken(widget.code);
    if (!mounted) return;
    if (poll.ok) {
      setState(() => _done = true);
      HapticFeedback.mediumImpact();
      Navigator.of(context).pop(poll.token);
      return;
    }
    setState(() {
      _error = poll.error == 'access_denied'
          ? widget.l.githubDeviceDenied
          : widget.l.githubDeviceExpired;
    });
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = widget.l;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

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
                    dark
                        ? 'assets/brand/github-light.png'
                        : 'assets/brand/github.png',
                    width: 22,
                    height: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l.githubDeviceTitle,
                      style: appSerif(size: 18, color: ink),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l.githubDeviceBody,
                style: appText(size: 13, color: dim, height: 1.6),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  color: dark ? Palette.surfaceAlt : Palette.surfaceLight,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Center(
                  child: SelectableText(
                    widget.code.userCode,
                    textDirection: TextDirection.ltr,
                    style: appText(
                      size: 28,
                      weight: FontWeight.w700,
                      color: ink,
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryFill(accent),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => launchUrl(
                    Uri.parse(widget.code.uri),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    l.githubDeviceOpen,
                    style: appText(
                      size: 14.5,
                      weight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (_error == null && !_done) ...<Widget>[
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Text(
                    _error ?? l.githubDeviceWaiting,
                    style: appText(
                      size: 12.5,
                      color: _error == null ? dim : ink,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
