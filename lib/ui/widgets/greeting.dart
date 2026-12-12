import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// Greeting that rotates on its own. Each phrase rises into place with a fade
/// and a small scale-up while the previous one lifts away, so the change reads
/// as motion rather than a plain cross-fade.
class RotatingGreeting extends StatefulWidget {
  const RotatingGreeting({
    super.key,
    required this.phrases,
    required this.color,
    required this.accent,
    this.interval = const Duration(seconds: 5),
  });

  final List<String> phrases;
  final Color color;
  final Color accent;
  final Duration interval;

  @override
  State<RotatingGreeting> createState() => _RotatingGreetingState();
}

class _RotatingGreetingState extends State<RotatingGreeting> {
  int _index = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % widget.phrases.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String raw = widget.phrases[_index % widget.phrases.length];
    // A trailing full stop sits on the baseline under Arabic serif and reads as
    // a stray dot, so greetings carry no final period.
    final String phrase = raw.replaceFirst(RegExp(r'[.\u06D4]\s*$'), '');
    return SizedBox(
      height: 112,
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 620),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (Widget? current, List<Widget> previous) {
            return Stack(
              alignment: Alignment.center,
              children: <Widget>[...previous, ?current],
            );
          },
          transitionBuilder: (Widget child, Animation<double> animation) {
            final bool incoming = child.key == ValueKey<String>(phrase);
            final Animation<double> curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            );
            final Animation<Offset> slide = Tween<Offset>(
              begin: Offset(0, incoming ? 0.55 : -0.45),
              end: Offset.zero,
            ).animate(curved);
            final Animation<double> scale = Tween<double>(
              begin: incoming ? 0.94 : 1.04,
              end: 1,
            ).animate(curved);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: slide,
                child: ScaleTransition(scale: scale, child: child),
              ),
            );
          },
          child: Text(
            phrase,
            key: ValueKey<String>(phrase),
            textAlign: TextAlign.center,
            style: appSerif(
              size: 30,
              weight: FontWeight.w500,
              color: widget.color,
              height: 1.35,
            ),
          ),
        ),
      ),
    );
  }
}
