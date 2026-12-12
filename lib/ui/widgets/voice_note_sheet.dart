import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/voice_notes.dart';

/// Recording a voice note: one sheet, a live timer, cancel, and send. It starts
/// recording as soon as it opens, because that is the thing he came to do.
class VoiceNoteSheet extends StatefulWidget {
  const VoiceNoteSheet({super.key});

  /// Returns the recorded file path, or null when he cancelled.
  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (BuildContext context) => const VoiceNoteSheet(),
    );
  }

  @override
  State<VoiceNoteSheet> createState() => _VoiceNoteSheetState();
}

class _VoiceNoteSheetState extends State<VoiceNoteSheet> {
  Timer? _tick;
  Duration _elapsed = Duration.zero;
  bool _started = false;
  bool _denied = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    final bool ok = await VoiceNotes.instance.start();
    if (!mounted) return;
    if (!ok) {
      setState(() => _denied = true);
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _started = true);
    _tick = Timer.periodic(const Duration(milliseconds: 250), (Timer _) {
      if (!mounted) return;
      setState(() => _elapsed = VoiceNotes.instance.elapsed);
    });
  }

  Future<void> _cancel() async {
    _tick?.cancel();
    await VoiceNotes.instance.cancel();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() => _sending = true);
    _tick?.cancel();
    final String? path = await VoiceNotes.instance.stop();
    if (!mounted) return;
    if (path == null) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pop(path);
  }

  @override
  void dispose() {
    _tick?.cancel();
    if (_started) {
      // Leaving any other way stops the recorder rather than leaving the mic on.
      VoiceNotes.instance.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(
      AccentChoice.sand,
      dark: dark,
    );

    return Material(
      type: MaterialType.transparency,
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: dim.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _denied
                      ? l.voiceNoteDenied
                      : (_started ? l.voiceNoteRecording : l.voiceNoteTitle),
                  textAlign: TextAlign.center,
                  style: appText(
                    size: 15,
                    weight: FontWeight.w600,
                    color: ink,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                if (!_denied) ...<Widget>[
                  Text(
                    VoiceNotes.clock(_elapsed),
                    style: appText(
                      size: 34,
                      weight: FontWeight.w700,
                      color: ink,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l.voiceNoteHint,
                    textAlign: TextAlign.center,
                    style: appText(size: 12.5, color: dim, height: 1.5),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: GestureDetector(
                          onTap: _cancel,
                          child: Container(
                            height: 50,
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
                                l.reminderCancel,
                                style: appText(
                                  size: 14.5,
                                  weight: FontWeight.w600,
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: GestureDetector(
                          onTap: _send,
                          child: Container(
                            height: 50,
                            decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Icon(
                                    Icons.send_rounded,
                                    size: 17,
                                    color: dark
                                        ? const Color(0xFF17150F)
                                        : Colors.white,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    l.voiceNoteSend,
                                    style: appText(
                                      size: 14.5,
                                      weight: FontWeight.w700,
                                      color: dark
                                          ? const Color(0xFF17150F)
                                          : Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      l.voiceNoteSettingsHint,
                      textAlign: TextAlign.center,
                      style: appText(size: 12.5, color: dim, height: 1.5),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
