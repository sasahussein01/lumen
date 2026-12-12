import 'dart:io';

import 'package:flutter/material.dart';


import '../../core/app_settings.dart';
import '../../core/theme.dart';

class AppMark extends StatelessWidget {
  const AppMark({super.key, this.size = 58, required this.accent});

  final double size;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: dark ? Palette.surface : Palette.surfaceLight,
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: dark ? Palette.stroke : const Color(0x14000000)),
        gradient: RadialGradient(
          colors: <Color>[accent.withValues(alpha: 0.22), accent.withValues(alpha: 0.04)],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.image_outlined,
          size: size * 0.40,
          color: (dark ? Palette.textFaint : Palette.textDimLight),
        ),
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
    return (parts.first.characters.first + parts[1].characters.first).toUpperCase();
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
        boxShadow: <BoxShadow>[
          BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: ClipOval(
        child: hasFile
            ? Image.file(File(path), fit: BoxFit.cover, width: size, height: size)
            : Center(
                child: Text(
                  _initials,
                  style: appText(size: size * 0.36, weight: FontWeight.w600, color: Colors.white),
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
    final Color color = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: appText(size: 11.5, weight: FontWeight.w600, color: color, letterSpacing: 1.1),
            ),
          ),
          if (trailing != null) trailing!,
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
  const GlassCloseButton({super.key, required this.onPressed, required this.color});

  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(Icons.close_rounded, size: 21, color: color.withValues(alpha: 0.7)),
      ),
    );
  }
}
