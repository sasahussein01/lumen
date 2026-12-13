import 'dart:async';
import 'dart:math';
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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

/// When this is set the sphere is drawn at that moment instead of running,
/// so a still frame is the same every time.
@visibleForTesting
double? debugOrbTime;

/// The sphere. It is not a painted disc: it is a dark glass body with one
/// light source, light moving inside it, a thin rim and a shadow that gives it
/// weight. The loudness in the room is carried by its light and its size,
/// never by a colour, and the three states differ in the material so a glance
/// from across the room is enough.
class _Orb extends StatefulWidget {
  const _Orb({
    required this.dark,
    required this.phase,
    required this.mic,
    this.debugLevel,
  });

  final bool dark;
  final String phase;
  final ValueNotifier<double> mic;
  final double? debugLevel;

  @override
  State<_Orb> createState() => _OrbState();
}

class _OrbState extends State<_Orb> with SingleTickerProviderStateMixin {
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  Ticker? _ticker;
  Duration _last = Duration.zero;
  double _t = 0;
  double _level = 0;
  double _listen = 0;
  double _think = 0;
  double _speak = 0;
  late final List<Offset> _grain;

  @override
  void initState() {
    super.initState();
    final Random r = Random(11);
    _grain = List<Offset>.generate(96, (int _) {
      final double a = r.nextDouble() * 2 * pi;
      final double d = sqrt(r.nextDouble()) * 0.95;
      return Offset(cos(a) * d, sin(a) * d);
    });
    _level = _target();
    _listen = widget.phase == 'listening' ? 1 : 0;
    _think = widget.phase == 'thinking' ? 1 : 0;
    _speak = widget.phase == 'speaking' ? 1 : 0;
    if (debugOrbTime != null) {
      _t = debugOrbTime!;
    } else {
      _ticker = createTicker(_onTick)..start();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _frame.dispose();
    super.dispose();
  }

  double _target() {
    if (widget.debugLevel != null) return widget.debugLevel!;
    if (widget.phase == 'listening') return widget.mic.value;
    if (widget.phase == 'speaking') {
      return AudioLevel.live.value ? AudioLevel.value.value : 0;
    }
    return 0;
  }

  static double _ease(double from, double to, double dt, double tau) =>
      from + (to - from) * (1 - exp(-dt / tau));

  void _onTick(Duration elapsed) {
    final double dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    if (dt == 0) return;
    _t += dt;
    // Sound moves the sphere quickly; the state it is in morphs gently.
    _level = _ease(_level, _target(), dt, 0.07);
    _listen = _ease(_listen, widget.phase == 'listening' ? 1 : 0, dt, 0.18);
    _think = _ease(_think, widget.phase == 'thinking' ? 1 : 0, dt, 0.18);
    _speak = _ease(_speak, widget.phase == 'speaking' ? 1 : 0, dt, 0.18);
    _frame.value++;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      height: 300,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _OrbPainter(this, widget.dark)),
            ),
          ),
          Icon(
            widget.phase == 'thinking'
                ? Icons.more_horiz_rounded
                : (widget.phase == 'speaking'
                      ? Icons.graphic_eq_rounded
                      : Icons.mic_rounded),
            size: 44,
            color: Colors.white.withValues(alpha: 0.94),
          ),
        ],
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.orb, this.dark) : super(repaint: orb._frame);

  final _OrbState orb;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    final double r = size.shortestSide / 2 - 34;
    final double level = orb._level;
    final double listen = orb._listen;
    final double think = orb._think;
    final double speak = orb._speak;
    final double t = orb._t;

    // Idle life: at silence the sphere breathes very slowly, and the breath
    // fades out the moment there is a real level to follow, so it can never
    // look like it is hearing something that is not there.
    final double breath =
        (sin(2 * pi * t / 5.0) + 1) / 2 * (1 - level) * listen;
    final double radius =
        r * (1 + 0.09 * level + 0.010 * breath + 0.006 * think);
    final Rect body = Rect.fromCircle(center: c, radius: radius);

    // The light the sphere throws into the page.
    if (dark) {
      final double halo = radius + 34 + 26 * level;
      final double thinkingLight = think * (0.02 + 0.02 * sin(t / 1.7));
      canvas.drawCircle(
        c,
        halo,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              Colors.white.withValues(
                alpha: 0.05 + 0.17 * level + 0.02 * speak + thinkingLight,
              ),
              Colors.white.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.35, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: halo)),
      );
    } else {
      canvas.drawCircle(
        c + const Offset(0, 18),
        radius * 0.94,
        Paint()
          ..color = const Color(0xFF2A2418).withValues(alpha: 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
      );
      canvas.drawCircle(
        c + const Offset(0, 4),
        radius,
        Paint()
          ..color = const Color(0xFF1B1712).withValues(alpha: 0.10)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }

    // The body. Dark is near-black glass, lifted enough to separate from the
    // page; light is a graphite pearl so it does not read as a hole.
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: dark
              ? const Alignment(0, -0.2)
              : const Alignment(-0.35, -0.45),
          radius: dark ? 1.05 : 1.25,
          colors: dark
              ? const <Color>[
                  Color(0xFF232221),
                  Color(0xFF121211),
                  Color(0xFF0A0A0A),
                ]
              : const <Color>[
                  Color(0xFF4A4845),
                  Color(0xFF1B1A18),
                  Color(0xFF080808),
                ],
          stops: dark
              ? const <double>[0.0, 0.62, 1.0]
              : const <double>[0.0, 0.55, 1.0],
        ).createShader(body),
    );

    // Inside the glass: two slow lobes of light that never sit still, and a
    // fixed grain, so the surface reads as a material and not as a blend.
    canvas.save();
    canvas.clipPath(Path()..addOval(body));
    for (final (double phase, double speed, double a) in <(double, double, double)>[
      (0.0, 0.34, 0.055),
      (2.1, -0.21, 0.045),
    ]) {
      final Offset p = c +
          Offset(cos(t * speed + phase) * 0.40 * radius,
              sin(t * speed + phase) * 0.32 * radius);
      final Rect lobe = Rect.fromCircle(center: p, radius: 0.66 * radius);
      canvas.drawCircle(
        p,
        0.66 * radius,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              Colors.white.withValues(alpha: a + 0.03 * level),
              Colors.white.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.0, 1.0],
          ).createShader(lobe),
      );
    }
    canvas.drawPoints(
      PointMode.points,
      <Offset>[
        for (final Offset g in orb._grain)
          c + Offset(g.dx * radius * 0.92, g.dy * radius * 0.92),
      ],
      Paint()
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: dark ? 0.05 : 0.045),
    );
    canvas.restore();

    // Light gathers in the middle while he speaks or while it answers.
    final double innerAlpha =
        (0.04 + 0.36 * level) * (0.35 + 0.65 * (listen + speak)) +
            0.06 * speak +
            0.05 * think;
    if (innerAlpha > 0.001) {
      final Rect inner = Rect.fromCircle(center: c, radius: radius * 0.82);
      canvas.drawCircle(
        c,
        radius * 0.82,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              Colors.white.withValues(alpha: innerAlpha),
              Colors.white.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.0, 1.0],
          ).createShader(inner),
      );
    }

    // The glass shell: one thin ring just inside the edge.
    canvas.drawCircle(
      c,
      radius * 0.90,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = Colors.white.withValues(alpha: dark ? 0.035 : 0.06),
    );

    // The edge, brighter on the lit side and brighter with the voice.
    final double rimTop = (dark ? 0.44 : 0.40) * (1 + 0.55 * level) +
        0.08 * speak +
        0.04 * breath;
    canvas.drawCircle(
      c,
      radius - 0.6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = SweepGradient(
          colors: <Color>[
            Colors.white.withValues(alpha: rimTop),
            Colors.white.withValues(alpha: 0.04),
            Colors.white.withValues(alpha: dark ? 0.10 : 0.16),
            Colors.white.withValues(alpha: rimTop),
          ],
          stops: const <double>[0.0, 0.36, 0.74, 1.0],
          transform: const GradientRotation(-1.85),
        ).createShader(body),
    );

    // Thinking: one arc of light travels the rim, one turn every three
    // seconds, so waiting never looks like listening.
    if (think > 0.01) {
      canvas.drawCircle(
        c,
        radius - 0.6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..shader = SweepGradient(
            colors: <Color>[
              Colors.white.withValues(alpha: 0.0),
              Colors.white.withValues(alpha: 0.60 * think),
              Colors.white.withValues(alpha: 0.0),
            ],
            stops: const <double>[0.0, 0.5, 1.0],
            transform: GradientRotation(t * 2 * pi / 3),
          ).createShader(body),
      );
    }

    // One small, hard piece of light, and a soft bloom under it: this is what
    // makes the surface read as glass rather than as a filled circle.
    final Offset hot = c + Offset(-radius * 0.44, -radius * 0.52);
    final double hotSize = radius * 0.22;
    final Rect hotRect = Rect.fromCircle(center: hot, radius: hotSize);
    canvas.drawCircle(
      hot,
      hotSize,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            Colors.white.withValues(alpha: (dark ? 0.26 : 0.22) + 0.06 * level),
            Colors.white.withValues(alpha: 0.0),
          ],
          stops: const <double>[0.0, 1.0],
        ).createShader(hotRect),
    );
    final Rect glintRect = Rect.fromCircle(center: hot, radius: radius * 0.045);
    canvas.drawCircle(
      hot,
      radius * 0.045,
      Paint()
        ..shader = RadialGradient(
          colors: <Color>[
            Colors.white.withValues(alpha: dark ? 0.60 : 0.46),
            Colors.white.withValues(alpha: dark ? 0.20 : 0.14),
          ],
          stops: const <double>[0.0, 1.0],
        ).createShader(glintRect),
    );
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.dark != dark;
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
