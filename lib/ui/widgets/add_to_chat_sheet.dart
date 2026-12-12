import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';

/// The "+" sheet: one place for everything that can go into a message, drawn
/// in the app's own language rather than a copy of the reference. Every card
/// and every row does something real.
class AddToChatSheet extends StatefulWidget {
  const AddToChatSheet({
    super.key,
    required this.webSearch,
    required this.onWebSearch,
    required this.onFiles,
    required this.onPhotos,
    required this.onCamera,
    required this.onVoice,
    required this.onProject,
    required this.onConnectors,
    this.projectName = '',
  });

  final bool webSearch;
  final ValueChanged<bool> onWebSearch;
  final VoidCallback onFiles;
  final VoidCallback onPhotos;
  final VoidCallback onCamera;
  final VoidCallback onVoice;
  final VoidCallback onProject;
  final VoidCallback onConnectors;
  final String projectName;

  static Future<void> show(
    BuildContext context, {
    required bool webSearch,
    required ValueChanged<bool> onWebSearch,
    required VoidCallback onFiles,
    required VoidCallback onPhotos,
    required VoidCallback onCamera,
    required VoidCallback onVoice,
    required VoidCallback onProject,
    required VoidCallback onConnectors,
    String projectName = '',
  }) {
    // Reduce Motion: open with no slide when the platform asks for less motion.
    final bool reduce = MediaQuery.disableAnimationsOf(context);
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      sheetAnimationStyle: reduce ? AnimationStyle.noAnimation : null,
      builder: (BuildContext context) => AddToChatSheet(
        webSearch: webSearch,
        onWebSearch: onWebSearch,
        onFiles: onFiles,
        onPhotos: onPhotos,
        onCamera: onCamera,
        onVoice: onVoice,
        onProject: onProject,
        onConnectors: onConnectors,
        projectName: projectName,
      ),
    );
  }

  @override
  State<AddToChatSheet> createState() => _AddToChatSheetState();
}

class _AddToChatSheetState extends State<AddToChatSheet> {
  late bool _web = widget.webSearch;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color card = dark ? Palette.surface : Palette.surfaceLight;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    // A Material ancestor, or every Text in here falls back to Flutter's red
    // on yellow debug style.
    return Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: appText(size: 15, color: ink),
        child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: dim.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l.addToChat,
                        style: appSerif(size: 19, color: ink),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dim.withValues(alpha: 0.12),
                        ),
                        child: Icon(Icons.close_rounded, size: 18, color: ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _SquareCard(
                        icon: Icons.upload_file_rounded,
                        label: l.filesLabel,
                        card: card,
                        ink: ink,
                        dim: dim,
                        accent: accent,
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onFiles();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SquareCard(
                        icon: Icons.photo_outlined,
                        label: l.photosLabel,
                        card: card,
                        ink: ink,
                        dim: dim,
                        accent: accent,
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onPhotos();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SquareCard(
                        icon: Icons.photo_camera_outlined,
                        label: l.cameraLabel,
                        card: card,
                        ink: ink,
                        dim: dim,
                        accent: accent,
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onCamera();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SquareCard(
                        icon: Icons.mic_none_rounded,
                        label: l.voiceRecordLabel,
                        card: card,
                        ink: ink,
                        dim: dim,
                        accent: accent,
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onVoice();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: <Widget>[
                      _SheetRow(
                        icon: Icons.inventory_2_outlined,
                        label: l.addToProject,
                        value: widget.projectName.isEmpty
                            ? l.projectNone
                            : widget.projectName,
                        ink: ink,
                        dim: dim,
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onProject();
                        },
                      ),
                      Divider(
                        height: 1,
                        indent: 18,
                        endIndent: 18,
                        color: dim.withValues(alpha: 0.14),
                      ),
                      _SheetRow(
                        icon: Icons.public_rounded,
                        label: l.webSearchRow,
                        ink: ink,
                        dim: dim,
                        trailing: Switch.adaptive(
                          value: _web,
                          activeTrackColor: accent,
                          activeThumbColor: Colors.white,
                          onChanged: (bool v) {
                            HapticFeedback.selectionClick();
                            setState(() => _web = v);
                            widget.onWebSearch(v);
                          },
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 18,
                        endIndent: 18,
                        color: dim.withValues(alpha: 0.14),
                      ),
                      _SheetRow(
                        icon: Icons.hub_outlined,
                        label: l.connectors,
                        ink: ink,
                        dim: dim,
                        showChevron: true,
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onConnectors();
                        },
                      ),
                    ],
                  ),
                ),
                ],
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class _SquareCard extends StatefulWidget {
  const _SquareCard({
    required this.icon,
    required this.label,
    required this.card,
    required this.ink,
    required this.dim,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color card;
  final Color ink;
  final Color dim;
  final Color accent;
  final VoidCallback onTap;

  @override
  State<_SquareCard> createState() => _SquareCardState();
}

class _SquareCardState extends State<_SquareCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 110),
        child: Container(
          height: 116,
          decoration: BoxDecoration(
            color: widget.card,
            borderRadius: BorderRadius.circular(20),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.accent.withValues(alpha: 0.12),
                ),
                child: Icon(widget.icon, size: 22, color: widget.accent),
              ),
              const SizedBox(height: 10),
              Text(
                widget.label,
                style: appText(size: 13, weight: FontWeight.w600, color: widget.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.icon,
    required this.label,
    required this.ink,
    required this.dim,
    this.value,
    this.trailing,
    this.onTap,
    this.showChevron = false,
  });

  final IconData icon;
  final String label;
  final Color ink;
  final Color dim;
  final String? value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 20, color: ink.withValues(alpha: 0.8)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: appText(size: 15.5, color: ink),
              ),
            ),
            if (value case final String text)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Text(text, style: appText(size: 13.5, color: dim)),
              ),
            ?trailing,
            if (showChevron)
              Icon(
                rtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
                size: 20,
                color: dim,
              ),
          ],
        ),
      ),
    );
  }
}
