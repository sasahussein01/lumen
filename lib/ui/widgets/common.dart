import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/theme.dart';

class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 58, required this.accent});

  final double size;

  /// Kept for call sites that pass the current accent; the mark itself is the
  /// artwork, which carries its own black and silver.
  final Color accent;

  @override
  Widget build(BuildContext context) {
    // The artwork is luminance-keyed to transparency, so it sits in its own
    // dark tile with padding: no crop edge, no rectangle, nothing clipped. The
    // full artwork, wordmark included, is used once it is large enough for the
    // wordmark to read; below that the mark alone is used.
    final String asset = size >= 96
        ? 'assets/brand/app-mark-full.png'
        : 'assets/brand/app-mark.png';
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.13),
      decoration: BoxDecoration(
        color: const Color(0xFF0E0E0D),
        borderRadius: BorderRadius.circular(size * 0.225),
      ),
      child: Image.asset(
        asset,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

class AvatarCircle extends StatelessWidget {
  const AvatarCircle({
    super.key,
    required this.settings,
    required this.accent,
    this.size = 44,
  });

  final AppSettings settings;
  final Color accent;
  final double size;

  String get _initials {
    final String name = settings.userName.trim();
    if (name.isEmpty) return 'L';
    final List<String> parts = name.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts[1].characters.first)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final String? path = settings.avatarPath;
    final bool hasFile = path != null && File(path).existsSync();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[accent, Color.lerp(accent, Colors.black, 0.28)!],
        ),
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0x1FFFFFFF)
              : const Color(0x14000000),
        ),
      ),
      child: ClipOval(
        child: hasFile
            ? Image.file(
                File(path),
                fit: BoxFit.cover,
                width: size,
                height: size,
              )
            : Center(
                child: Text(
                  _initials,
                  style: appText(
                    size: size * 0.36,
                    weight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel({super.key, required this.text, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final Color color = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.55);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: appText(
                size: 11.5,
                weight: FontWeight.w600,
                color: color,
                letterSpacing: 1.1,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class CupertinoChevron extends StatelessWidget {
  const CupertinoChevron({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return Icon(
      rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
      size: 20,
      color: color,
    );
  }
}

class GlassCloseButton extends StatelessWidget {
  const GlassCloseButton({
    super.key,
    required this.onPressed,
    required this.color,
  });

  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(
          Icons.close_rounded,
          size: 21,
          color: color.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}
