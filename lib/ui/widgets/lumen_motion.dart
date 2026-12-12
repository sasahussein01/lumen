import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Small, offline vector accents. The surrounding UI carries the meaning;
/// the animation is decorative and never takes over a control or its label.
class LumenMotion extends StatelessWidget {
  const LumenMotion(
    this.asset, {
    super.key,
    required this.color,
    required this.width,
    required this.height,
    required this.fallback,
    this.repeat = false,
    this.zoom = 1,
    this.mirrorInRtl = false,
  });

  final String asset;
  final Color color;
  final double width;
  final double height;
  final Widget fallback;
  final bool repeat;
  final double zoom;
  final bool mirrorInRtl;

  @override
  Widget build(BuildContext context) {
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    final bool rtl =
        mirrorInRtl && Directionality.of(context) == TextDirection.rtl;
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRect(
          child: reduce
              ? Center(child: fallback)
              : Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(
                    rtl ? -zoom : zoom,
                    zoom,
                    1,
                  ),
                  child: Lottie.asset(
                    'assets/lottie/$asset.json',
                    fit: BoxFit.contain,
                    frameRate: const FrameRate(20),
                    repeat: repeat,
                    delegates: LottieDelegates(
                      values: <ValueDelegate<dynamic>>[
                        ValueDelegate.color(const <String>['**'], value: color),
                        ValueDelegate.strokeColor(const <String>[
                          '**',
                        ], value: color),
                      ],
                    ),
                    frameBuilder: (context, child, composition) =>
                        composition == null ? Center(child: fallback) : child,
                    errorBuilder: (context, error, stackTrace) =>
                        Center(child: fallback),
                  ),
                ),
        ),
      ),
    );
  }
}
