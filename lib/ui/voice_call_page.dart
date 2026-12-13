import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../core/app_settings.dart';
import '../core/errors.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../data/voice.dart';
import '../state/app_state.dart';

/// Talking to Lumen with his voice, hands free: he speaks, the reply is spoken
/// back, and then it listens again. The conversation is a real one in his chat
/// list, so everything said here can be read and kept afterwards.
///
/// Nothing in here can hang silently: every state the screen can be in has
/// words on it, and there is always a button that ends the call.
class VoiceCallPage extends StatefulWidget {
  const VoiceCallPage({
    super.key,
    required this.state,
    required this.conversationId,
    this.debugHeard,
  });

  final AppState state;
  final String conversationId;

  /// Only the screenshot test sets this: it puts the screen in the listening
  /// state with a line he said, without opening the microphone.
  final String? debugHeard;

  @override
  State<VoiceCallPage> createState() => _VoiceCallPageState();
}

enum _Phase { idle, listening, thinking, speaking, blocked }

class _VoiceCallPageState extends State<VoiceCallPage> {
  final SpeechToText _speech = SpeechToText();
  _Phase _phase = _Phase.idle;
  String _heard = '';
  String _said = '';
  String? _error;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    if (widget.debugHeard != null) {
      _phase = _Phase.listening;
      _heard = widget.debugHeard!;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  @override
  void dispose() {
    _closed = true;
    // Leaving the screen must not throw: a phone without a speech engine has
    // nothing to stop, and that is not an error worth showing anyone.
    _quietly(() => _speech.stop());
    _quietly(Voice.instance.stop);
    super.dispose();
  }

  void _quietly(Future<void> Function() work) {
    try {
      unawaited(work().catchError((Object _) {}));
    } catch (_) {}
  }

  Conversation? get _conv {
    for (final Conversation c in widget.state.conversations) {
      if (c.id == widget.conversationId) return c;
    }
    return null;
  }

  Future<void> _begin() async {
    final bool ok = await _speech.initialize(
      onError: (SpeechRecognitionError e) {
        if (!mounted || _closed) return;
        // The recogniser's own wording is English plumbing; he gets the short
        // Arabic line and a way to try again.
        setState(() {
          _phase = _Phase.blocked;
          _error = e.permanent
              ? L10nScope.of(context).callNoMic
              : L10nScope.of(context).callHeardNothing;
        });
      },
    );
    if (!mounted || _closed) return;
    if (!ok) {
      setState(() {
        _phase = _Phase.blocked;
        _error = L10nScope.of(context).callNoMic;
      });
      return;
    }
    await _listen();
  }

  Future<void> _listen() async {
    if (!mounted || _closed) return;
    setState(() {
      _phase = _Phase.listening;
      _heard = '';
      _error = null;
    });
    await _speech.listen(
      localeId: 'ar_EG',
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      onResult: (SpeechRecognitionResult r) {
        if (!mounted || _closed) return;
        setState(() => _heard = r.recognizedWords);
        if (r.finalResult) _asked(r.recognizedWords);
      },
    );
  }

  /// He finished a sentence: send it, wait for the reply, then say it out loud
  /// and listen again.
  Future<void> _asked(String text) async {
    final String words = text.trim();
    if (words.isEmpty) {
      await _listen();
      return;
    }
    _quietly(() => _speech.stop());
    if (!mounted || _closed) return;
    setState(() {
      _phase = _Phase.thinking;
      _said = '';
    });
    final Conversation? conv = _conv;
    if (conv == null) {
      setState(() {
        _phase = _Phase.blocked;
        _error = L10nScope.of(context).callNoChat;
      });
      return;
    }
    try {
      await widget.state.send(words);
      while (widget.state.streaming && !_closed) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
      if (!mounted || _closed) return;
      final ChatMessage? reply = conv.messages.isEmpty
          ? null
          : conv.messages.last;
      final String answer = reply?.text.trim() ?? '';
      if (answer.isEmpty) {
        setState(() {
          _phase = _Phase.blocked;
          _error = reply?.error ?? L10nScope.of(context).callNoAnswer;
        });
        return;
      }
      setState(() {
        _said = answer;
        _phase = _Phase.speaking;
      });
      await Voice.instance.speak(answer);
      // Wait for the voice to actually finish before the microphone opens
      // again, otherwise Lumen ends up listening to itself.
      while (Voice.instance.speakingText.value != null && !_closed) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }
      if (!mounted || _closed) return;
      await _listen();
    } catch (e) {
      if (!mounted || _closed) return;
      setState(() {
        _phase = _Phase.blocked;
        _error = friendlyError(e);
      });
    }
  }

  Future<void> _stopEverything() async {
    _quietly(() => _speech.stop());
    _quietly(Voice.instance.stop);
    if (!mounted) return;
    setState(() => _phase = _Phase.idle);
  }

  String _status(L10n l) {
    switch (_phase) {
      case _Phase.listening:
        return l.callListening;
      case _Phase.thinking:
        return l.callThinking;
      case _Phase.speaking:
        return l.callSpeaking;
      case _Phase.blocked:
        return l.callStopped;
      case _Phase.idle:
        return l.callReady;
    }
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final bool live = _phase == _Phase.listening || _phase == _Phase.speaking;

    return Scaffold(
      backgroundColor: dark ? Palette.bg : const Color(0xFFF4F3EE),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l.callTitle,
                      style: appText(
                        size: 16,
                        weight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      _stopEverything();
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ink.withValues(alpha: 0.06),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.close_rounded, size: 18, color: ink),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              _Orb(accent: accent, live: live, dark: dark),
              const SizedBox(height: 26),
              Text(
                _status(l),
                textAlign: TextAlign.center,
                style: appText(size: 17, weight: FontWeight.w600, color: ink),
              ),
              const SizedBox(height: 14),
              if (_heard.isNotEmpty)
                Text(
                  _heard,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: appText(size: 13.5, color: dim, height: 1.6),
                ),
              if (_said.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _said,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: appText(size: 14.5, color: ink, height: 1.7),
                ),
              ],
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: appText(size: 12.5, color: accent, height: 1.6),
                ),
              ],
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  _CallButton(
                    icon: _phase == _Phase.speaking
                        ? Icons.volume_off_rounded
                        : Icons.stop_rounded,
                    label: l.stop,
                    accent: accent,
                    ink: ink,
                    onTap: _stopEverything,
                  ),
                  const SizedBox(width: 14),
                  _CallButton(
                    icon: _phase == _Phase.listening
                        ? Icons.mic_rounded
                        : Icons.mic_none_rounded,
                    label: _phase == _Phase.listening
                        ? l.callMute
                        : l.callAgain,
                    accent: accent,
                    ink: ink,
                    filled: _phase == _Phase.listening,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      if (_phase == _Phase.listening) {
                        _stopEverything();
                      } else {
                        _listen();
                      }
                    },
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

/// The breathing circle. It is still when the app asks for still frames, so a
/// screenshot of this screen is the same on every run.
class _Orb extends StatefulWidget {
  const _Orb({required this.accent, required this.live, required this.dark});

  final Color accent;
  final bool live;
  final bool dark;

  @override
  State<_Orb> createState() => _OrbState();
}

class _OrbState extends State<_Orb> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.live) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _Orb old) {
    super.didUpdateWidget(old);
    if (widget.live && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.live && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (BuildContext context, Widget? child) {
        final double t = still ? 0.35 : _c.value;
        return Container(
          width: 190,
          height: 190,
          alignment: Alignment.center,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Container(
                width: 150 + 34 * t,
                height: 150 + 34 * t,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.accent.withValues(alpha: 0.10 + 0.06 * t),
                ),
              ),
              Container(
                width: 118,
                height: 118,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.accent.withValues(alpha: 0.20),
                ),
              ),
              Icon(Icons.graphic_eq_rounded, size: 40, color: widget.accent),
            ],
          ),
        );
      },
    );
  }
}

class _CallButton extends StatelessWidget {
  const _CallButton({
    required this.icon,
    required this.label,
    required this.accent,
    required this.ink,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final Color ink;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: filled ? accent : ink.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: filled ? accent : ink.withValues(alpha: 0.10),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 18, color: filled ? Colors.white : ink),
            const SizedBox(width: 8),
            Text(
              label,
              style: appText(
                size: 13.5,
                weight: FontWeight.w600,
                color: filled ? Colors.white : ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
