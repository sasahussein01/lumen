import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import 'composer.dart' show AttachmentTile;
import 'lumen_motion.dart';

/// The home screen's composer, built to the Claude mobile reference: one white
/// card with a soft edge, a pale pill row across the top of it, the field under
/// that, and a single row of round controls along the bottom.
///
/// Sizes are the reference's own, measured off the 1080x2400 screenshot at 3x:
/// card 24 radius and 16 margins, pill row 38 high, black voice circle 34,
/// outlined circles 29, model pill 29 high.
///
/// The controls keep those drawn sizes, but each one sits inside a taller box:
/// a 29px circle is a 29px target, and a thumb misses it. The boxes are 44 high
/// and 38-40 wide, which leaves the drawing where the reference puts it and
/// gives the touch somewhere to land.
class HomeComposer extends StatefulWidget {
  const HomeComposer({
    super.key,
    required this.controller,
    required this.modelName,
    required this.onSend,
    required this.onStop,
    required this.onAttach,
    required this.onPickModel,
    required this.onVoice,
    required this.onDictate,
    this.attachments = const <Attachment>[],
    this.onRemoveAttachment,
    this.streaming = false,
    this.searchOn = false,
    this.onToggleSearch,
    this.listening = false,
    this.focusNode,
    this.effort = 1,
    this.onCycleEffort,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String modelName;
  final VoidCallback onSend;
  final VoidCallback onStop;
  final VoidCallback onAttach;
  final VoidCallback onPickModel;
  final VoidCallback onVoice;
  final VoidCallback onDictate;
  final List<Attachment> attachments;
  final void Function(Attachment attachment)? onRemoveAttachment;
  final bool streaming;
  final bool searchOn;
  final VoidCallback? onToggleSearch;
  final bool listening;

  /// 0 quick, 1 balanced, 2 deep. The chip in the row shows it and cycles it.
  final int effort;
  final VoidCallback? onCycleEffort;

  @override
  State<HomeComposer> createState() => _HomeComposerState();
}

class _HomeComposerState extends State<HomeComposer> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  bool get _hasText => widget.controller.text.trim().isNotEmpty;

  /// The slash popup is open while he is still typing the command word: one
  /// line, starting with a slash, no space yet.
  bool get _slashOpen {
    final String t = widget.controller.text;
    return t.startsWith('/') && !t.contains('\n') && !t.contains(' ');
  }

  String get _slashQuery =>
      _slashOpen ? widget.controller.text.substring(1).toLowerCase() : '';

  /// The commands the popup offers, filtered by what he has typed after the
  /// slash. The Arabic word and a short Latin one both match, because his
  /// keyboard switches languages mid-thought.
  List<_QuickCommand> _commands(L10n l) {
    final List<_QuickCommand> all = <_QuickCommand>[
      _QuickCommand(
        latin: 'remind',
        label: l.cmdRemind,
        body: l.cmdRemindBody,
        icon: Icons.alarm_rounded,
      ),
      _QuickCommand(
        latin: 'search',
        label: l.cmdSearch,
        body: l.cmdSearchBody,
        icon: Icons.public_rounded,
      ),
      _QuickCommand(
        latin: 'voice',
        label: l.cmdVoice,
        body: l.cmdVoiceBody,
        icon: Icons.graphic_eq_rounded,
      ),
      _QuickCommand(
        latin: 'code',
        label: l.cmdCode,
        body: l.cmdCodeBody,
        icon: Icons.code_rounded,
      ),
      _QuickCommand(
        latin: 'summarize',
        label: l.cmdSummarize,
        body: l.cmdSummarizeBody,
        icon: Icons.summarize_rounded,
      ),
    ];
    final String q = _slashQuery;
    if (q.isEmpty) return all;
    return all
        .where(
          (c) =>
              c.label.startsWith(q) ||
              c.latin.startsWith(q) ||
              c.latin.contains(q),
        )
        .toList();
  }

  void _insert(String text) {
    widget.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    widget.focusNode?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final HomeColors h = HomeColors.of(Theme.of(context).brightness);
    final bool action = widget.streaming || _hasText;
    final bool listening = widget.listening;

    final Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: h.card,
        borderRadius: BorderRadius.circular(24),
        // The hairline is always there, transparent until the mic is open, so
        // the card never shifts a pixel when the ring appears.
        border: Border.all(
          color: listening
              ? h.burst.withValues(alpha: 0.34)
              : Colors.transparent,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: listening ? h.burst.withValues(alpha: 0.12) : h.shadow,
            blurRadius: listening ? 30 : 24,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // The pale row across the top of the card, exactly as the screenshot
          // he sent: the clay web-search label on one side, the grey line on
          // the other. It never changes shape, not while a reply streams and
          // not when the field is focused, so the card is the same card in
          // every state.
          _PillRow(
            colors: h,
            onTap: widget.onToggleSearch,
            children: <Widget>[
              Text(
                l.webSearchPill,
                style: appText(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: h.signal,
                ),
              ),
              const Spacer(),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Text(
                  widget.searchOn ? l.webSearchOn : l.webSearchOff,
                  key: ValueKey<bool>(widget.searchOn),
                  style: appText(
                    size: 12,
                    color: widget.searchOn ? h.signal : h.ink,
                  ),
                ),
              ),
            ],
          ),
          if (widget.attachments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final Attachment a in widget.attachments)
                    AttachmentTile(
                      attachment: a,
                      onRemove: () => widget.onRemoveAttachment?.call(a),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 11, 9, 4),
            child: TextField(
              controller: widget.controller,
              focusNode: widget.focusNode,
              minLines: 1,
              maxLines: 4,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              style: appText(size: 16.5, color: h.ink, height: 1.32),
              cursorColor: h.burst,
              cursorWidth: 1.6,
              cursorRadius: const Radius.circular(2),
              scrollPadding: const EdgeInsets.only(bottom: 140),
              decoration: InputDecoration.collapsed(
                // The reply's own state shows here, in the line the placeholder
                // already occupies, so the card keeps one shape.
                hintText: listening
                    ? l.listeningNow
                    : (widget.streaming && !_hasText
                          ? l.replying
                          : l.homeComposerHint),
                hintStyle: appText(
                  size: 16.5,
                  color: widget.streaming && !_hasText && !listening
                      ? h.signal
                      : h.grey,
                  height: 1.32,
                ),
              ),
            ),
          ),
          // The chip row: the effort indicator he can cycle and a way into the
          // quick commands. Quiet by default, tinted when effort is not the
          // balanced middle.
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
            child: Row(
              children: <Widget>[
                _Chip(
                  icon: Icons.psychology_alt_outlined,
                  label: l.effortChip(
                    widget.effort == 0
                        ? l.effortFast
                        : (widget.effort == 2 ? l.effortDeep : l.effortBalanced),
                  ),
                  on: widget.effort != 1,
                  colors: h,
                  onTap: widget.onCycleEffort,
                ),
                const SizedBox(width: 6),
                _Chip(
                  icon: Icons.terminal_rounded,
                  label: l.quickCommandsChip,
                  on: false,
                  colors: h,
                  onTap: () => _insert('/'),
                ),
              ],
            ),
          ),
          // One 44-high row: the drawing is the reference's, the targets are a
          // thumb's. A 44 row plus 8 of padding either side keeps the card at
          // the reference's 140.
          SizedBox(
            height: 44,
            child: Row(
              children: <Widget>[
                // Voice: hands-free. Tap, speak, tap again and it sends.
                _RoundButton(
                  size: 34,
                  box: 40,
                  color: listening ? h.burst : h.ink,
                  onTap: widget.onVoice,
                  label: l.voiceMode,
                  pulse: listening && !MediaQuery.disableAnimationsOf(context),
                  haptic: HapticFeedback.mediumImpact,
                  child: listening
                      ? LumenMotion(
                          'recording',
                          color: h.card,
                          width: 23,
                          height: 21,
                          repeat: true,
                          zoom: 1.24,
                          fallback: _WaveBars(color: h.card),
                        )
                      : _WaveBars(color: h.card),
                ),
                const SizedBox(width: 2),
                // Dictation: the words land in the field for editing.
                _RoundButton(
                  size: 29,
                  box: 38,
                  color: h.pale,
                  onTap: widget.onDictate,
                  label: l.dictate,
                  child: Icon(
                    Icons.mic_none_rounded,
                    size: 17,
                    color: listening ? h.burst : h.ink,
                  ),
                ),
                const Spacer(),
                _ModelPill(
                  label: widget.modelName,
                  colors: h,
                  onTap: widget.onPickModel,
                ),
                const SizedBox(width: 5),
                // Empty: attach. Written: send. Streaming: stop. The circle
                // changes colour and the glyph scales in from under the last
                // one, so the button never blinks out of existence.
                _RoundButton(
                  size: 29,
                  box: 40,
                  color: action ? h.burst : h.pale,
                  onTap: widget.streaming
                      ? widget.onStop
                      : (action ? widget.onSend : widget.onAttach),
                  label: widget.streaming
                      ? l.stop
                      : (action ? l.send : l.attachFile),
                  haptic: action
                      ? HapticFeedback.lightImpact
                      : HapticFeedback.selectionClick,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 170),
                    transitionBuilder: (Widget child, Animation<double> a) =>
                        FadeTransition(
                          opacity: a,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.72, end: 1).animate(
                              CurvedAnimation(
                                parent: a,
                                curve: Curves.easeOutBack,
                              ),
                            ),
                            child: child,
                          ),
                        ),
                    child: Icon(
                      widget.streaming
                          ? Icons.stop_rounded
                          : (action
                                ? Icons.arrow_upward_rounded
                                : Icons.add_rounded),
                      key: ValueKey<String>(
                        widget.streaming ? 'stop' : (action ? 'send' : 'add'),
                      ),
                      size: action ? 18 : 20,
                      color: action ? Colors.white : h.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_slashOpen)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _QuickCommandSheet(
              commands: _commands(l),
              colors: h,
              onPick: (c) => _insert(c.body),
            ),
          ),
        card,
      ],
    );
  }
}

/// One entry in the slash popup.
class _QuickCommand {
  const _QuickCommand({
    required this.latin,
    required this.label,
    required this.body,
    required this.icon,
  });

  final String latin;
  final String label;
  final String body;
  final IconData icon;
}

/// The popup itself: a rounded card of rows that sits above the composer, one
/// per command, with the words it will put in the field.
class _QuickCommandSheet extends StatelessWidget {
  const _QuickCommandSheet({
    required this.commands,
    required this.colors,
    required this.onPick,
  });

  final List<_QuickCommand> commands;
  final HomeColors colors;
  final void Function(_QuickCommand command) onPick;

  @override
  Widget build(BuildContext context) {
    if (commands.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.ink.withValues(alpha: 0.08)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colors.shadow,
            blurRadius: 24,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (int i = 0; i < commands.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => onPick(commands[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: <Widget>[
                    Icon(commands[i].icon, size: 17, color: colors.signal),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        commands[i].label,
                        style: appText(
                          size: 14,
                          weight: FontWeight.w600,
                          color: colors.ink,
                        ),
                      ),
                    ),
                    Text(
                      commands[i].body.trim(),
                      style: appText(size: 11.5, color: colors.grey),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A small chip: quiet outline when off, tinted when it is carrying a state.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    required this.on,
    required this.colors,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool on;
  final HomeColors colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: on
              ? colors.signal.withValues(alpha: 0.14)
              : colors.pale,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: on
                ? colors.signal.withValues(alpha: 0.38)
                : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: on ? colors.signal : colors.grey),
            const SizedBox(width: 5),
            Text(
              label,
              style: appText(
                size: 12,
                weight: FontWeight.w600,
                color: on ? colors.signal : colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The 38-high pale row inside the card. Tappable when it is a control, still
/// when it is a status line.
class _PillRow extends StatefulWidget {
  const _PillRow({
    required this.colors,
    required this.children,
    this.onTap,
  });

  final HomeColors colors;
  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  State<_PillRow> createState() => _PillRowState();
}

class _PillRowState extends State<_PillRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final Widget row = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: _down
            ? Color.alphaBlend(
                widget.colors.ink.withValues(alpha: 0.04),
                widget.colors.pale,
              )
            : widget.colors.pale,
        borderRadius: BorderRadius.circular(19),
      ),
      child: Row(children: widget.children),
    );
    if (widget.onTap == null) return row;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap!.call();
        },
        child: row,
      ),
    );
  }
}

/// A round control drawn at the reference's size inside a bigger target, with
/// a press dip and an optional listening pulse behind it.
class _RoundButton extends StatefulWidget {
  const _RoundButton({
    required this.size,
    required this.box,
    required this.color,
    required this.onTap,
    required this.child,
    this.label,
    this.pulse = false,
    this.haptic,
  });

  final double size;
  final double box;
  final Color color;
  final VoidCallback onTap;
  final Widget child;
  final String? label;
  final bool pulse;
  final Future<void> Function()? haptic;

  @override
  State<_RoundButton> createState() => _RoundButtonState();
}

class _RoundButtonState extends State<_RoundButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: () {
          widget.haptic?.call();
          widget.onTap();
        },
        child: SizedBox(
          width: widget.box,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: <Widget>[
              if (widget.pulse) _Pulse(color: widget.color, size: widget.box),
              AnimatedScale(
                scale: _down ? 0.9 : 1,
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    color: widget.color,
                    shape: BoxShape.circle,
                  ),
                  child: Center(child: widget.child),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two rings leaving the voice circle while it records.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (BuildContext context, Widget? child) => CustomPaint(
      size: Size.square(widget.size),
      painter: _PulsePainter(_c.value, widget.color),
    ),
  );
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width / 2, size.height / 2);
    for (int i = 0; i < 2; i++) {
      final double phase = (t + i * 0.5) % 1.0;
      final double r = 15 + 9 * phase;
      final double alpha = (1 - phase) * 0.34;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.t != t || old.color != color;
}

/// Still waveform when idle, whilst loading, or with reduced motion.
class _WaveBars extends StatelessWidget {
  const _WaveBars({required this.color});

  final Color color;
  static const List<double> _heights = <double>[6, 11, 16, 11, 6];

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (final double height in _heights)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1.1),
          child: Container(
            width: 2.2,
            height: height,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(1.6),
            ),
          ),
        ),
    ],
  );
}

class _ModelPill extends StatefulWidget {
  const _ModelPill({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final HomeColors colors;
  final VoidCallback onTap;

  @override
  State<_ModelPill> createState() => _ModelPillState();
}

class _ModelPillState extends State<_ModelPill> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: SizedBox(
        height: 44,
        child: Center(
          child: AnimatedScale(
            scale: _down ? 0.96 : 1,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            child: Container(
              height: 29,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: widget.colors.pale,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Center(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: appText(size: 13.5, color: widget.colors.ink),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
