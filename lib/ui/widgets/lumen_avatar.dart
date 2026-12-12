import 'dart:math' as math;
import 'dart:ui' show PathMetric, Tangent;

import 'package:flutter/material.dart';

/// The assistant's avatar, and the one piece of the app allowed to move on its
/// own.
///
/// At rest it is the Lumen mark: an open ring with a four-point spark inside.
/// While a reply is being written it morphs into a pencil that writes a
/// calligraphic stroke and then erases it, over and over at an even tempo, so
/// it reads as writing rather than strobing. When the answer lands the pencil
/// morphs back to the mark and the motion stops.
///
/// Every shape is built from real geometry: the stroke is a variable-width
/// polygon swept along a cubic, the pencil has a graphite point, a sharpened
/// cone, a body, a ferrule and an eraser, and the pencil tip follows the edge
/// of the stroke as it draws.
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
    duration: const Duration(milliseconds: 460),
  );

  /// One draw-and-erase cycle, 2.8 seconds.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2800),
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
      _loop.animateTo(1, duration: const Duration(milliseconds: 620)).then((_) {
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

/// The mark on its own, at any size, with no animation. Used where the brand
/// should simply be present.
class LumenMark extends StatelessWidget {
  const LumenMark({super.key, required this.color, this.size = 24});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _AvatarPainter(morph: 0, cycle: 0, color: color),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Geometry
// ---------------------------------------------------------------------------

/// The stroke the pencil writes, in unit space.
final Path _strokePath = Path()
  ..moveTo(0.075, 0.735)
  ..cubicTo(0.155, 0.505, 0.245, 0.815, 0.345, 0.700)
  ..cubicTo(0.395, 0.645, 0.425, 0.615, 0.475, 0.590);

/// Width along the stroke, in unit space: thin at both ends, full in the
/// middle, the way a real pen behaves.
double _strokeWidth(double t) {
  final double bell = math.pow(math.sin(math.pi * t.clamp(0.0, 1.0)), 0.55).toDouble();
  return 0.092 * (0.62 + 0.38 * bell);
}

/// A filled polygon that follows [source] with a varying thickness. Flutter
/// only strokes with one width, so a calligraphic line has to be built as an
/// outline: sample the curve, step to either side along the normal, and close
/// the two sides together.
Path _variableStroke(
  Path source,
  double Function(double t) width, {
  double from = 0,
  double to = 1,
  int steps = 56,
}) {
  final List<PathMetric> metrics = source.computeMetrics().toList();
  if (metrics.isEmpty) return Path();
  final PathMetric metric = metrics.first;
  final double a = from.clamp(0.0, 1.0);
  final double b = to.clamp(0.0, 1.0);
  if (b - a <= 0.001) return Path();
  final List<Offset> left = <Offset>[];
  final List<Offset> right = <Offset>[];
  for (int i = 0; i <= steps; i++) {
    final double t = a + (b - a) * (i / steps);
    final Tangent? tan = metric.getTangentForOffset(metric.length * t);
    if (tan == null) continue;
    final Offset normal = Offset(-tan.vector.dy, tan.vector.dx);
    final double half = width(t) / 2;
    left.add(tan.position + normal * half);
    right.add(tan.position - normal * half);
  }
  if (left.length < 2) return Path();
  final Path out = Path()..moveTo(left.first.dx, left.first.dy);
  for (final Offset p in left.skip(1)) {
    out.lineTo(p.dx, p.dy);
  }
  for (final Offset p in right.reversed) {
    out.lineTo(p.dx, p.dy);
  }
  out.close();
  return out;
}

/// Where the drawing edge sits on the stroke for a given cycle position.
double _strokeProgress(double cycle) {
  if (cycle <= 0.42) return cycle / 0.42; // drawing
  if (cycle <= 0.52) return 1; // holding the finished line
  return (1 - (cycle - 0.52) / 0.48).clamp(0.0, 1.0); // erasing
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
    final double s = size.shortestSide;
    // The mark clears out faster than the pencil arrives, so the two glyphs
    // are never both at full strength on top of each other.
    final double markOpacity =
        math.pow(1 - morph, 1.7).clamp(0.0, 1.0).toDouble();
    final double pencilOpacity =
        math.pow(morph, 0.75).clamp(0.0, 1.0).toDouble();

    if (markOpacity > 0.01) {
      canvas.save();
      canvas.translate(s / 2, s / 2);
      canvas.scale(0.86 + 0.14 * markOpacity);
      canvas.translate(-s / 2, -s / 2);
      _paintMark(canvas, s, color.withValues(alpha: markOpacity));
      canvas.restore();
    }

    if (pencilOpacity > 0.01) {
      canvas.save();
      canvas.translate(s / 2, s / 2);
      canvas.scale(0.9 + 0.1 * pencilOpacity);
      canvas.translate(-s / 2, -s / 2);
      _paintWriting(canvas, s, color.withValues(alpha: pencilOpacity));
      canvas.restore();
    }
  }

  /// The mark: an open ring with a spark inside. The ring has a deliberate gap
  /// at the top right so the shape reads as a mark rather than a circle, and
  /// the spark is drawn with concave sides.
  void _paintMark(Canvas canvas, double s, Color ink) {
    final Offset c = Offset(s / 2, s / 2);
    final double r = s * 0.315;
    final Paint ring = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.064
      ..strokeCap = StrokeCap.round;
    const double start = -math.pi * 0.12;
    const double sweep = math.pi * 1.70;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      start,
      sweep,
      false,
      ring,
    );

    // A second, shorter arc just inside the opening end, thinner, so the tail
    // tapers instead of stopping dead.
    final Paint tail = Paint()
      ..color = ink.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.036
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      start + sweep - 0.18,
      0.20,
      false,
      tail,
    );

    final double spark = s * 0.170;
    final Path star = Path()
      ..moveTo(c.dx, c.dy - spark)
      ..quadraticBezierTo(c.dx + spark * 0.16, c.dy - spark * 0.16,
          c.dx + spark, c.dy)
      ..quadraticBezierTo(c.dx + spark * 0.16, c.dy + spark * 0.16,
          c.dx, c.dy + spark)
      ..quadraticBezierTo(c.dx - spark * 0.16, c.dy + spark * 0.16,
          c.dx - spark, c.dy)
      ..quadraticBezierTo(c.dx - spark * 0.16, c.dy - spark * 0.16,
          c.dx, c.dy - spark)
      ..close();
    canvas.drawPath(star, Paint()..color = ink);
  }

  /// The pencil and the stroke it is writing.
  void _paintWriting(Canvas canvas, double s, Color ink) {
    // Erasing keeps the start of the line and eats it from the far end.
    final double to = _strokeProgress(cycle);

    final Path scaled = _transformPath(_strokePath, s);
    if (to > 0.005) {
      final Path outline = _variableStroke(
        scaled,
        (double t) => _strokeWidth(t) * s,
        to: to,
      );
      canvas.drawPath(outline, Paint()..color = ink.withValues(alpha: 0.92));
    }

    // The pencil rides the drawing edge.
    // PathMetrics is a lazy one-shot iterable: materialise it before testing
    // it, or the later read finds nothing left.
    final List<PathMetric> metrics = scaled.computeMetrics().toList();
    final PathMetric? metric = metrics.isEmpty ? null : metrics.first;
    final Tangent? edge =
        metric?.getTangentForOffset((metric.length * to).clamp(0.0, metric.length));
    final Offset tip = edge?.position ?? Offset(s * 0.86, s * 0.38);
    // The pencil's own axis runs along the stroke, so the body trails out of
    // the line the way a real pencil does instead of cutting across it.
    final double angle = edge == null
        ? -math.pi * 0.22
        : math.atan2(edge.vector.dy, edge.vector.dx);
    _paintPencil(canvas, s, ink, tip, angle);
  }

  Path _transformPath(Path source, double s) {
    final Path target = Path();
    final PathMetric metric = source.computeMetrics().first;
    final double len = metric.length;
    for (double d = 0; d <= len; d += len / 90) {
      final Tangent? tan = metric.getTangentForOffset(d);
      if (tan == null) continue;
      final Offset p = tan.position * s;
      if (d == 0) {
        target.moveTo(p.dx, p.dy);
      } else {
        target.lineTo(p.dx, p.dy);
      }
    }
    return target;
  }

  /// A pencil in its own frame: graphite point at the origin, sharpened cone,
  /// body, ferrule, eraser, with the point at [tip] and the body trailing at
  /// [angle].
  void _paintPencil(
    Canvas canvas,
    double s,
    Color ink,
    Offset tip,
    double angle,
  ) {
    final double h = s * 0.048; // half thickness
    final double cone = s * 0.128; // graphite point to the end of the cone
    final double body = s * 0.200; // painted body
    final double ferrule = s * 0.041;
    final double eraser = s * 0.053;

    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(angle);

    // Graphite point.
    final Path point = Path()
      ..moveTo(0, 0)
      ..lineTo(s * 0.052, -h * 0.30)
      ..lineTo(s * 0.052, h * 0.30)
      ..close();
    canvas.drawPath(point, Paint()..color = ink);

    // Sharpened cone: the wood between the point and the body.
    final Path conePath = Path()
      ..moveTo(s * 0.052, -h * 0.30)
      ..lineTo(cone, -h)
      ..lineTo(cone, h)
      ..lineTo(s * 0.052, h * 0.30)
      ..close();
    canvas.drawPath(conePath, Paint()..color = ink.withValues(alpha: 0.42));

    // Body.
    final RRect bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(cone, -h, body, h * 2),
      Radius.circular(s * 0.012),
    );
    canvas.drawRRect(bodyRect, Paint()..color = ink);

    // A lighter channel down the middle of the body, so the barrel reads as
    // round rather than flat.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cone + s * 0.03, -h * 0.34, body - s * 0.06, h * 0.42),
        Radius.circular(h * 0.2),
      ),
      Paint()..color = ink.withValues(alpha: 0.30),
    );

    // Ferrule: two thin bands with a gap.
    final double fx = cone + body;
    canvas.drawRect(
      Rect.fromLTWH(fx, -h, ferrule * 0.34, h * 2),
      Paint()..color = ink.withValues(alpha: 0.55),
    );
    canvas.drawRect(
      Rect.fromLTWH(fx + ferrule * 0.62, -h, ferrule * 0.34, h * 2),
      Paint()..color = ink.withValues(alpha: 0.55),
    );

    // Eraser.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(fx + ferrule, -h * 0.92, eraser, h * 1.84),
        Radius.circular(h * 0.55),
      ),
      Paint()..color = ink.withValues(alpha: 0.34),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      old.morph != morph || old.cycle != cycle || old.color != color;
}
