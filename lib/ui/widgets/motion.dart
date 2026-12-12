import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';

class StreamingDots extends StatefulWidget {
  const StreamingDots({super.key, required this.color, this.size = 6});

  final Color color;
  final double size;

  @override
  State<StreamingDots> createState() => _StreamingDotsState();
}

class _StreamingDotsState extends State<StreamingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(3, (int i) {
            final double t = (_controller.value + i * 0.18) % 1.0;
            final double scale = 0.55 + 0.45 * (t < 0.5 ? t * 2 : (1 - t) * 2);
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.size * 0.4),
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.45 + 0.5 * scale),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

class BlinkingCursor extends StatefulWidget {
  const BlinkingCursor({super.key, required this.color});

  final Color color;

  @override
  State<BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.15, end: 1).animate(_controller),
      child: Container(
        width: 8,
        height: 17,
        margin: const EdgeInsets.only(left: 3, bottom: 1),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

class ErrorNote extends StatelessWidget {
  const ErrorNote({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.error_outline_rounded, size: 18, color: scheme.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: appText(
                size: 13,
                color: scheme.onErrorContainer,
                height: 1.4,
              ),
            ),
          ),
          if (onRetry != null) ...<Widget>[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onRetry,
              child: Icon(Icons.refresh_rounded, size: 18, color: scheme.error),
            ),
          ],
        ],
      ),
    );
  }
}

class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration delay;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.08),
    end: Offset.zero,
  ).animate(_fade);

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Claude-style thinking line: "Think" with a live seconds counter while the
/// model is working, then "Thought for 12s" once the answer starts.
class ThinkingLine extends StatefulWidget {
  const ThinkingLine({
    super.key,
    required this.started,
    required this.accent,
    this.done,
  });

  final DateTime started;
  final DateTime? done;
  final Color accent;

  @override
  State<ThinkingLine> createState() => _ThinkingLineState();
}

class _ThinkingLineState extends State<ThinkingLine> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    if (widget.done == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void didUpdateWidget(ThinkingLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.done != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool running = widget.done == null;
    final int seconds = (widget.done ?? DateTime.now())
        .difference(widget.started)
        .inSeconds
        .clamp(0, 3600);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (running)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 7),
            child: StreamingDots(color: widget.accent, size: 4),
          )
        else
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 13,
              color: scheme.onSurface.withValues(alpha: 0.35),
            ),
          ),
        Text(
          running
              ? L10nScope.of(context).thinkingFor(seconds)
              : L10nScope.of(context).thoughtFor(seconds),
          style: appText(
            size: 11.5,
            weight: FontWeight.w500,
            color: scheme.onSurface.withValues(alpha: running ? 0.55 : 0.4),
            letterSpacing: 0.2,
          ),
        ),
      ],
    );
  }
}

/// Message appear: a short fade and lift that drives itself, so a message can
/// never stay invisible if a timer or controller fails to start.
class MessageAppear extends StatelessWidget {
  const MessageAppear({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double t, Widget? inner) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - t)),
            child: inner,
          ),
        );
      },
      child: child,
    );
  }
}
