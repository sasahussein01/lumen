import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../profile_page.dart';
import '../widgets/common.dart';
import 'models_page.dart';
import 'settings_subpages.dart';

class SettingsScaffold extends StatelessWidget {
  const SettingsScaffold({
    super.key,
    required this.title,
    required this.children,
    this.accent,
    this.brightness,
    this.actions,
  });

  final String title;
  final List<Widget> children;
  final Color? accent;
  final Brightness? brightness;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return GlassScaffold(
      background: AppBackground(
        accent: accent ?? scheme.primary,
        brightness: brightness ?? Theme.of(context).brightness,
      ),
      contentAwareBrightness: true,
      appBar: GlassAppBar(
        title: Text(
          title,
          style: appText(size: 17, weight: FontWeight.w600, color: scheme.onSurface),
        ),
        leading: GlassIconButton(
          icon: Icon(rtl ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
          buttonSize: GlassButtonSize.small,
        ),
        actions: actions,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 92, 16, 40),
        children: children,
      ),
    );
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final Color accent = accentColorOf(state.settings.accent);
    final ColorScheme scheme = Theme.of(context).colorScheme;

    Widget tile({
      required IconData icon,
      required String title,
      String? subtitle,
      required VoidCallback onTap,
    }) {
      return GlassListTile(
        leading: Icon(icon, size: 20, color: accent),
        title: Text(title, style: appText(size: 15, weight: FontWeight.w500, color: scheme.onSurface)),
        subtitle: subtitle == null
            ? null
            : Text(
                subtitle,
                style: appText(size: 12.5, color: scheme.onSurface.withValues(alpha: 0.5)),
              ),
        trailing: CupertinoChevron(color: scheme.onSurface.withValues(alpha: 0.3)),
        onTap: onTap,
      );
    }

    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        return SettingsScaffold(
          title: l.settings,
          accent: accent,
          children: <Widget>[
            SectionLabel(text: l.profile),
            GlassGroupedSection(
              surfaceStyle: GlassSurfaceStyle.solid,
              children: <Widget>[
                tile(
                  icon: Icons.person_outline_rounded,
                  title: l.profile,
                  subtitle: state.settings.userName,
                  onTap: () => Navigator.of(context).push<void>(GlassPageRoute(
                    builder: (BuildContext context) => ProfilePage(state: state),
                  )),
                ),
              ],
            ),
            SectionLabel(text: l.appearance),
            GlassGroupedSection(
              surfaceStyle: GlassSurfaceStyle.solid,
              children: <Widget>[
                tile(
                  icon: Icons.palette_outlined,
                  title: l.appearance,
                  subtitle: l.themeMode,
                  onTap: () => Navigator.of(context).push<void>(GlassPageRoute(
                    builder: (BuildContext context) => AppearancePage(state: state),
                  )),
                ),
                tile(
                  icon: Icons.tune_rounded,
                  title: l.chatBehavior,
                  onTap: () => Navigator.of(context).push<void>(GlassPageRoute(
                    builder: (BuildContext context) => BehaviorPage(state: state),
                  )),
                ),
                tile(
                  icon: Icons.notes_rounded,
                  title: l.defaultSystemPrompt,
                  onTap: () => Navigator.of(context).push<void>(GlassPageRoute(
                    builder: (BuildContext context) => PromptsPage(state: state),
                  )),
                ),
                tile(
                  icon: Icons.image_outlined,
                  title: l.attachments,
                  subtitle: '${state.settings.imageQuality}%',
                  onTap: () => Navigator.of(context).push<void>(GlassPageRoute(
                    builder: (BuildContext context) => AttachmentsPage(state: state),
                  )),
                ),
              ],
            ),
            SectionLabel(text: l.models),
            GlassGroupedSection(
              surfaceStyle: GlassSurfaceStyle.solid,
              children: <Widget>[
                tile(
                  icon: Icons.memory_rounded,
                  title: l.models,
                  subtitle: state.activeProvider.name,
                  onTap: () => Navigator.of(context).push<void>(GlassPageRoute(
                    builder: (BuildContext context) => ModelsPage(state: state),
                  )),
                ),
              ],
            ),
            SectionLabel(text: l.data),
            GlassGroupedSection(
              surfaceStyle: GlassSurfaceStyle.solid,
              children: <Widget>[
                tile(
                  icon: Icons.storage_rounded,
                  title: l.data,
                  onTap: () => Navigator.of(context).push<void>(GlassPageRoute(
                    builder: (BuildContext context) => DataPage(state: state),
                  )),
                ),
                tile(
                  icon: Icons.info_outline_rounded,
                  title: l.about,
                  subtitle: 'v0.1.0',
                  onTap: () => Navigator.of(context).push<void>(GlassPageRoute(
                    builder: (BuildContext context) => const AboutPage(),
                  )),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
