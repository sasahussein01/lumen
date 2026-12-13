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
import '../data/audio_level.dart';
import '../data/models.dart';
import '../data/voice.dart';
import '../state/app_state.dart';
import 'chat_page.dart';
import 'settings/voice_picker_sheet.dart';

/// Talking to Lumen with his voice, hands free: he speaks, the reply is spoken
/// back, and then it listens again. The conversation is a real one in his chat
/// list, so everything said here can be read and kept afterwards.
///
/// The circle in the middle is the whole screen. It moves with the loudness of
/// the audio that is actually playing: his microphone while he talks, and the
/// file Lumen is speaking from while it answers. Nothing here pulses on a
/// timer, because a pulse that runs on its own says "I am listening" whether or
/// not it is.
class VoiceCallPage extends StatefulWidget {
  const VoiceCallPage({
    super.key,
    required this.state,
    required this.conversationId,
    this.debugHeard,
    this.debugPhase,
    this.debugLevel,
  });

  final AppState state;
  final String conversationId;

  /// Only the screenshot test sets these: they put the screen in a given state
  /// at a given loudness without opening the microphone.
  final String? debugHeard;
  final String? debugPhase;
  final double? debugLevel;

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
  bool _muted = false;

  /// The microphone's loudness, 0 to 1, straight from the recogniser.
  final ValueNotifier<double> _mic = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    if (widget.debugPhase != null) {
      _phase = _Phase.values.firstWhere(
        (_Phase p) => p.name == widget.debugPhase,
        orElse: () => _Phase.idle,
      );
      _heard = widget.debugHeard ?? '';
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  @override
  void dispose() {
    _closed = true;
    AudioLevel.stop();
    _quietly(() => _speech.stop());
    _quietly(Voice.instance.stop);
    _mic.dispose();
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
      _muted = false;
    });
    await _speech.listen(
      localeId: 'ar_EG',
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      onSoundLevelChange: (double level) {
        // The recogniser reports roughly 0 to 10; the screen wants 0 to 1.
        _mic.value = (level / 10).clamp(0.0, 1.0);
      },
      onResult: (SpeechRecognitionResult r) {
        if (!mounted || _closed) return;
        setState(() => _heard = r.recognizedWords);
        if (r.finalResult) _asked(r.recognizedWords);
      },
    );
  }

  /// He finished a sentence: send it, wait for the reply, then say it out loud
  /// and listen again. The same circle carries both turns.
  Future<void> _asked(String text) async {
    final String words = text.trim();
    if (words.isEmpty) {
      await _listen();
      return;
    }
    _quietly(() => _speech.stop());
    _mic.value = 0;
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
      AudioLevel.stop();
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
    AudioLevel.stop();
    _mic.value = 0;
    if (!mounted) return;
    setState(() => _phase = _Phase.idle);
  }

  /// The microphone button: off stops the listening and stays off until he
  /// taps it again, so the circle cannot keep looking like it is hearing him.
  Future<void> _toggleMute() async {
    HapticFeedback.selectionClick();
    if (_muted || _phase != _Phase.listening) {
      await _stopEverything();
      await _listen();
      return;
    }
    _quietly(() => _speech.stop());
    _mic.value = 0;
    if (!mounted) return;
    setState(() {
      _muted = true;
      _phase = _Phase.idle;
    });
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
        return _muted ? l.callMuted : l.callReady;
    }
  }

  String _pill(L10n l) {
    switch (_phase) {
      case _Phase.listening:
        return l.callStopListening;
      case _Phase.thinking:
        return l.callThinking;
      case _Phase.speaking:
        return l.callStopSpeaking;
      case _Phase.blocked:
        return l.callAgain;
      case _Phase.idle:
        return l.callTalk;
    }
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final Color page = dark ? const Color(0xFF0B0A09) : const Color(0xFFF4F3EE);
    final Color button = dark
        ? Colors.white.withValues(alpha: 0.08)
        : ink.withValues(alpha: 0.06);

    return Scaffold(
      backgroundColor: page,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  _CircleButton(
                    icon: Icons.tune_rounded,
                    background: button,
                    color: ink,
                    onTap: () => VoicePickerSheet.show(context),
                  ),
                  const Spacer(),
                  _CircleButton(
                    icon: Icons.chat_bubble_outline_rounded,
                    background: button,
                    color: ink,
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (BuildContext _) => ChatPage(
                          state: widget.state,
                          conversationId: widget.conversationId,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(flex: 2),
              _Orb(
                accent: accent,
                dark: dark,
                phase: _phase.name,
                mic: _mic,
                debugLevel: widget.debugLevel,
              ),
              const SizedBox(height: 30),
              Text(
                _status(l),
                textAlign: TextAlign.center,
                style: appText(size: 17, weight: FontWeight.w600, color: ink),
              ),
              const SizedBox(height: 10),
              if (_heard.isNotEmpty)
                Text(
                  _heard,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: appText(size: 13, color: dim, height: 1.6),
                ),
              if (_said.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  _said,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: appText(size: 14, color: ink, height: 1.65),
                ),
              ],
              if (_error != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: appText(size: 12.5, color: accent, height: 1.6),
                ),
              ],
              const Spacer(flex: 2),
              Row(
                children: <Widget>[
                  _CircleButton(
                    icon: Icons.close_rounded,
                    background: dark ? Colors.white : ink,
                    color: dark ? const Color(0xFF0B0A09) : page,
                    size: 54,
                    onTap: () {
                      _stopEverything();
                      Navigator.of(context).pop();
                    },
                  ),
                  const SizedBox(width: 10),
                  _CircleButton(
                    icon: _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    background: button,
                    color: ink,
                    size: 54,
                    onTap: _toggleMute,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        if (_phase == _Phase.listening ||
                            _phase == _Phase.speaking ||
                            _phase == _Phase.thinking) {
                          _stopEverything();
                        } else {
                          _listen();
                        }
                      },
                      child: Container(
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: button,
                          borderRadius: BorderRadius.circular(27),
                        ),
                        child: Text(
                          _pill(l),
                          style: appText(
                            size: 14,
                            weight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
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

/// The circle. It is drawn from Lumen's own clay, never a photograph, and its
/// size and halo follow the loudness that is actually in the room.
class _Orb extends StatelessWidget {
  const _Orb({
    required this.accent,
    required this.dark,
    required this.phase,
    required this.mic,
    this.debugLevel,
  });

  final Color accent;
  final bool dark;
  final String phase;
  final ValueNotifier<double> mic;
  final double? debugLevel;

  @override
  Widget build(BuildContext context) {
    final bool listening = phase == 'listening';
    final bool speaking = phase == 'speaking';
    final bool thinking = phase == 'thinking';

    return SizedBox(
      width: 300,
      height: 300,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // The halo, and the body, both driven by the loudness of the moment.
          ValueListenableBuilder<double>(
            valueListenable: listening ? mic : AudioLevel.value,
            builder: (BuildContext context, double heard, Widget? _) {
              final double level =
                  debugLevel ?? (listening || speaking ? heard : 0);
              // Speaking without a file to measure (the phone's own engine) is
              // shown as a still ring, not as a pulse that means nothing.
              final bool measured =
                  debugLevel != null ||
                  (speaking && AudioLevel.live.value) ||
                  listening;
              final double body = 232 + (measured ? 26 * level : 0);
              final double halo = 268 + (measured ? 30 * level : 0);
              final Color clay = dark
                  ? const Color(0xFFC15F3C)
                  : const Color(0xFFB4532F);
              return Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Container(
                    width: halo,
                    height: halo,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      // Lumen's own clay, not the theme accent: the circle is
                      // the brand moment of this screen and stays warm in both.
                      color: clay.withValues(
                        alpha:
                            (thinking ? 0.06 : 0.12) +
                            (measured ? 0.16 * level : 0),
                      ),
                    ),
                  ),
                  Container(
                    width: body,
                    height: body,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: <Color>[
                          Color.lerp(
                            clay,
                            dark ? const Color(0xFF3A2019) : Colors.white,
                            thinking ? 0.45 : 0.10,
                          )!,
                          Color.lerp(clay, const Color(0xFF7A3320), 0.35)!,
                        ],
                        stops: const <double>[0.0, 1.0],
                      ),
                    ),
                  ),
                  Icon(
                    thinking
                        ? Icons.more_horiz_rounded
                        : (speaking
                              ? Icons.graphic_eq_rounded
                              : Icons.mic_rounded),
                    size: 46,
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.background,
    required this.color,
    required this.onTap,
    this.size = 44,
  });

  final IconData icon;
  final Color background;
  final Color color;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Icon(icon, size: size * 0.44, color: color),
      ),
    );
  }
}
