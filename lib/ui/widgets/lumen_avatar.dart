import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The assistant's avatar, and the one piece of the app that is allowed to move
/// on its own.
///
/// At rest it is the Lumen mark: a soft ring with a tilted stroke through it.
/// While a reply is being written it morphs into a pencil, and the pencil draws
/// a stroke that is then erased, over and over, at a slow even tempo so it reads
/// as writing rather than strobing. When the answer lands it morphs back to the
/// mark and stops.
class LumenAvatar extends StatefulWidget {
  const LumenAvatar({
    super.key,
    required this.color,
    this.size = 22,
    this.working = false,
  });

  final Color color;
  final double size;
  final bool working;

  @override
  State<LumenAvatar> createState() => _LumenAvatarState();
}

class _LumenAvatarState extends State<LumenAvatar>
    with TickerProviderStateMixin {
  /// Morph between the mark (0) and the pencil (1).
  late final AnimationController _morph = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  /// The draw and erase cycle, one full stroke every 2.6 seconds.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();
    if (widget.working) {
      // Start at the mark and morph in, even when the reply is already
      // streaming on the first frame: the change should always be visible.
      _morph.forward();
      _loop.repeat();
    }
  }

  @override
  void didUpdateWidget(LumenAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.working == oldWidget.working) return;
    if (widget.working) {
      _morph.forward();
      _loop.repeat();
    } else {
      _morph.reverse();
      // Let the stroke finish erasing, then stop.
      _loop.animateTo(1, duration: const Duration(milliseconds: 520)).then((_) {
        if (mounted && !widget.working) _loop.reset();
      });
    }
  }

  @override
  void dispose() {
    _morph.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[_morph, _loop]),
          builder: (BuildContext context, Widget? child) {
            return CustomPaint(
              painter: _AvatarPainter(
                morph: _morph.value,
                cycle: _loop.value,
                color: widget.color,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter({
    required this.morph,
    required this.cycle,
    required this.color,
  });

  final double morph;
  final double cycle;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width;
    final Offset centre = Offset(s / 2, s / 2);
    final double markOpacity = (1 - morph).clamp(0.0, 1.0);
    final double pencilOpacity = morph.clamp(0.0, 1.0);

    if (markOpacity > 0.01) {
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      canvas.scale(0.75 + 0.25 * markOpacity);
      canvas.translate(-centre.dx, -centre.dy);
      _paintMark(canvas, size, color.withValues(alpha: markOpacity));
      canvas.restore();
    }

    if (pencilOpacity > 0.01) {
      canvas.save();
      canvas.translate(centre.dx, centre.dy);
      // The pencil settles in from a slight tilt, so the change reads as a
      // transform rather than a swap.
      canvas.rotate(-0.5 * (1 - pencilOpacity));
      canvas.scale(0.85 + 0.15 * pencilOpacity);
      canvas.translate(-centre.dx, -centre.dy);
      _paintPencil(canvas, size, color.withValues(alpha: pencilOpacity));
      _paintStroke(canvas, size, color.withValues(alpha: pencilOpacity));
      canvas.restore();
    }
  }

  /// The mark: a ring with a gap, and a stroke leaning through it.
  void _paintMark(Canvas canvas, Size size, Color tint) {
    final double s = size.width;
    final Paint ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.085
      ..strokeCap = StrokeCap.round
      ..color = tint;
    final Rect rect = Rect.fromCircle(
      center: Offset(s / 2, s / 2),
      radius: s * 0.29,
    );
    canvas.drawArc(rect, math.pi * 0.32, math.pi * 1.36, false, ring);

    final Paint slash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.085
      ..strokeCap = StrokeCap.round
      ..color = tint;
    canvas.drawLine(
      Offset(s * 0.58, s * 0.32),
      Offset(s * 0.42, s * 0.68),
      slash,
    );
  }

  /// The pencil: a tapered body with a tip and a ferrule line, tilted the same
  /// way as the mark's stroke so the morph reads as the stroke growing a body.
  void _paintPencil(Canvas canvas, Size size, Color tint) {
    final double s = size.width;
    final Offset tail = Offset(s * 0.63, s * 0.30);
    final Offset neck = Offset(s * 0.40, s * 0.55);
    final Offset tip = Offset(s * 0.30, s * 0.68);

    final Paint body = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.13
      ..strokeCap = StrokeCap.round
      ..color = tint;
    canvas.drawLine(tail, neck, body);

    final Path wedge = Path()
      ..moveTo(neck.dx + s * 0.06, neck.dy - s * 0.06)
      ..lineTo(neck.dx - s * 0.06, neck.dy + s * 0.06)
      ..lineTo(tip.dx, tip.dy)
      ..close();
    canvas.drawPath(wedge, Paint()..color = tint);

    final Paint ferrule = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.05
      ..strokeCap = StrokeCap.round
      ..color = tint.withValues(alpha: 0.55);
    canvas.drawLine(
      Offset(s * 0.585, s * 0.345),
      Offset(s * 0.655, s * 0.415),
      ferrule,
    );
  }

  /// The stroke the pencil draws and then erases: a shallow arc that grows from
  /// nothing to full and back, once per cycle.
  void _paintStroke(Canvas canvas, Size size, Color tint) {
    final double s = size.width;
    // Draw over the first 60% of the cycle, erase over the last 40%.
    final double progress = cycle < 0.6
        ? Curves.easeInOut.transform(cycle / 0.6)
        : 1 - Curves.easeInOut.transform((cycle - 0.6) / 0.4);
    if (progress <= 0.01) return;

    final Path path = Path()
      ..moveTo(s * 0.30, s * 0.62)
      ..quadraticBezierTo(s * 0.48, s * 0.44, s * 0.72, s * 0.52);
    final Paint pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round
      ..color = tint.withValues(alpha: 0.85);

    for (final ui.PathMetric metric in path.computeMetrics()) {
      canvas.drawPath(
        metric.extractPath(0, metric.length * progress),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_AvatarPainter old) {
    return old.morph != morph || old.cycle != cycle || old.color != color;
  }
}
