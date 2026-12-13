import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/theme.dart';

/// A glass button that shows its words.
///
/// [GlassButton] takes `label` for screen readers only: pass a label and an
/// icon and the button draws the icon alone. That is how the save button on
/// several pages ended up as a bare tick, and how the model chips in the
/// provider editor became empty circles. This draws the words inside the
/// button and keeps the label for accessibility.
class GlassTextButton extends StatelessWidget {
  const GlassTextButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.mini = false,
    this.prominent = false,
    this.tintColor,
    this.foreground,
  });

  final Widget icon;
  final String label;
  final VoidCallback onTap;

  /// The compact size used inside rows and chips.
  final bool mini;

  /// The filled accent button used for the one primary action on a page.
  final bool prominent;

  final Color? tintColor;

  /// Overrides the text and icon colour, for a button on a coloured surface.
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color fg =
        foreground ?? (prominent ? scheme.surface : scheme.onSurface);
    return GlassButton.custom(
      onTap: onTap,
      label: label,
      size: mini ? GlassButtonSize.mini : GlassButtonSize.small,
      style: prominent ? GlassButtonStyle.prominent : GlassButtonStyle.filled,
      tintColor: tintColor,
      surfaceStyle: GlassSurfaceStyle.solid,
      height: mini ? 32 : 42,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: mini ? 11 : 15),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            IconTheme.merge(
              data: IconThemeData(color: fg, size: mini ? 14 : 17),
              child: icon,
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: appText(
                  size: mini ? 12 : 13.5,
                  weight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
