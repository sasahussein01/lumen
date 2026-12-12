import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/terminal_bridge.dart';

/// The terminal row: one code to paste, one switch, one way to disconnect.
/// Everything here is about the phone: the bridge listens on the loopback
/// address only, so nothing is exposed to a network.
class TerminalSheet extends StatefulWidget {
  const TerminalSheet({super.key, required this.settings, required this.onSettings});

  final AppSettings settings;
  final void Function(AppSettings next) onSettings;

  static Future<void> show(
    BuildContext context, {
    required AppSettings settings,
    required void Function(AppSettings next) onSettings,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) =>
          TerminalSheet(settings: settings, onSettings: onSettings),
    );
  }

  @override
  State<TerminalSheet> createState() => _TerminalSheetState();
}

class _TerminalSheetState extends State<TerminalSheet> {
  bool _busy = false;
  bool _copied = false;

  Future<void> _start() async {
    setState(() => _busy = true);
    await TerminalBridge.instance.start();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _stop() async {
    setState(() => _busy = true);
    await TerminalBridge.instance.stop();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: TerminalBridge.instance.pasteLine));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future<void>.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final TerminalBridge b = TerminalBridge.instance;

    return Material(
      type: MaterialType.transparency,
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
                Text(
                  l.terminalTitle,
                  textAlign: TextAlign.center,
                  style: appText(size: 16, weight: FontWeight.w700, color: ink),
                ),
                const SizedBox(height: 6),
                Text(
                  l.terminalBody,
                  textAlign: TextAlign.center,
                  style: appText(size: 12.5, color: dim, height: 1.6),
                ),
                const SizedBox(height: 16),
                if (!b.running) ...<Widget>[
                  GestureDetector(
                    onTap: _busy ? null : _start,
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Center(
                        child: Text(
                          _busy ? l.terminalWorking : l.terminalMakeCode,
                          style: appText(
                            size: 14.5,
                            weight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ] else ...<Widget>[
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    decoration: BoxDecoration(
                      color: dark ? Palette.surfaceAlt : const Color(0xFFF1EEE8),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: dark ? Palette.stroke : const Color(0x14000000),
                      ),
                    ),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: SelectableText(
                        b.pasteLine,
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 12,
                          height: 1.5,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: GestureDetector(
                          onTap: _copy,
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Icon(
                                  _copied
                                      ? Icons.check_rounded
                                      : Icons.copy_rounded,
                                  size: 16,
                                  color: accent,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _copied ? l.terminalCopied : l.terminalCopy,
                                  style: appText(
                                    size: 13.5,
                                    weight: FontWeight.w600,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _busy ? null : _stop,
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: dark
                                  ? Palette.stroke
                                  : const Color(0x22000000),
                            ),
                          ),
                          child: Center(
                            child: Text(
                              l.terminalStop,
                              style: appText(
                                size: 13.5,
                                weight: FontWeight.w600,
                                color: const Color(0xFFB4482F),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Icon(
                        b.linked
                            ? Icons.link_rounded
                            : Icons.link_off_rounded,
                        size: 16,
                        color: b.linked ? accent : dim,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          b.linked ? l.terminalLinked : l.terminalWaiting,
                          style: appText(
                            size: 12.5,
                            color: b.linked ? ink : dim,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                  decoration: BoxDecoration(
                    color: dark ? Palette.surface : Palette.surfaceLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: dark ? Palette.stroke : const Color(0x11000000),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              l.terminalConfirmTitle,
                              style: appText(
                                size: 14,
                                weight: FontWeight.w600,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l.terminalConfirmBody,
                              style: appText(size: 11.5, color: dim, height: 1.45),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: widget.settings.confirmTerminalCommands,
                        activeThumbColor: accent,
                        onChanged: (bool v) => widget.onSettings(
                          widget.settings.copyWith(confirmTerminalCommands: v),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l.terminalLimits,
                  textAlign: TextAlign.center,
                  style: appText(size: 11.5, color: dim, height: 1.55),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
