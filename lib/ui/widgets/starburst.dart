import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The radiating mark that sits above the welcome headline on the home
/// screen, in the same place and at the same weight as the reference.
///
/// Twelve tapered rays leave a small open centre, each one a different length
/// so the burst reads as a mark rather than a mechanical star.
class Starburst extends StatelessWidget {
  const Starburst({super.key, required this.color, this.size = 39});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _BurstPainter(color),
  );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.color);

  final Color color;

  /// Ray lengths as a fraction of the radius, clockwise from the top.
  static const List<double> _lengths = <double>[
    1,
    .93,
    1,
    .88,
    1,
    .95,
    1,
    .9,
    1,
    .96,
    1,
    .92,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double r = size.width / 2;
    final Offset c = Offset(r, r);
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    const int count = 12;
    for (int i = 0; i < count; i++) {
      final double angle = (i / count) * 2 * math.pi - math.pi / 2;
      final Offset dir = Offset(math.cos(angle), math.sin(angle));
      final Offset side = Offset(-dir.dy, dir.dx);
      final double inner = r * .12;
      final double outer = r * _lengths[i];
      final double width = r * .125;
      final Offset belly = c + dir * (inner + (outer - inner) * .42);
      final Path ray = Path()
        ..moveTo(c.dx + dir.dx * inner, c.dy + dir.dy * inner)
        ..quadraticBezierTo(
          belly.dx + side.dx * width,
          belly.dy + side.dy * width,
          c.dx + dir.dx * outer,
          c.dy + dir.dy * outer,
        )
        ..quadraticBezierTo(
          belly.dx - side.dx * width,
          belly.dy - side.dy * width,
          c.dx + dir.dx * inner,
          c.dy + dir.dy * inner,
        )
        ..close();
      canvas.drawPath(ray, paint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) => oldDelegate.color != color;
}
