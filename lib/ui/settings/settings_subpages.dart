import 'dart:io';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'settings_page.dart';

class _Row extends StatelessWidget {
  const _Row({required this.title, this.subtitle, required this.trailing});

  final String title;
  final String? subtitle;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: appText(size: 15, weight: FontWeight.w500, color: scheme.onSurface)),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: appText(size: 12, color: scheme.onSurface.withValues(alpha: 0.5)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionLabel(text: title),
        GlassGroupedSection(surfaceStyle: GlassSurfaceStyle.solid, children: children),
      ],
    );
  }
}

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final AppSettings s = state.settings;
    final Color accent = accentColorOf(s.accent);

    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        return SettingsScaffold(
          title: l.appearance,
          accent: accent,
          children: <Widget>[
            _Section(
              title: l.themeMode,
              children: <Widget>[
                _Row(
                  title: l.themeMode,
                  trailing: GlassSegmentedControl(
                    segments: <GlassSegment>[
                      GlassSegment(label: l.systemMode),
                      GlassSegment(label: l.lightMode),
                      GlassSegment(label: l.darkMode),
                    ],
                    selectedIndex: s.themeMode.index,
                    onSegmentSelected: (int index) {
                      state.updateSettings(s.copyWith(themeMode: ThemeMode.values[index]));
                    },
                  ),
                ),
                _Row(
                  title: l.language,
                  trailing: GlassSegmentedControl(
                    segments: <GlassSegment>[
                      GlassSegment(label: l.systemLanguage),
                      GlassSegment(label: l.arabicLabel),
                      GlassSegment(label: l.englishLabel),
                    ],
                    selectedIndex: s.language == 'ar'
                        ? 1
                        : s.language == 'en'
                            ? 2
                            : 0,
                    onSegmentSelected: (int index) {
                      final String code = index == 1 ? 'ar' : (index == 2 ? 'en' : 'system');
                      state.updateSettings(s.copyWith(language: code));
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Row(
                    children: AccentChoice.values.map((AccentChoice choice) {
                      final Color c = accentColorOf(choice);
                      final bool selected = choice == s.accent;
                      return Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: GestureDetector(
                          onTap: () => state.updateSettings(s.copyWith(accent: choice)),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
                                width: 2.4,
                              ),
                            ),
                            child: selected
                                ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
                                : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            _Section(
              title: l.fontSize,
              children: <Widget>[
                _Row(
                  title: l.fontSize,
                  subtitle: '${(s.fontScale * 100).round()}%',
                  trailing: SizedBox(
                    width: 160,
                    child: GlassSlider(
                      value: s.fontScale,
                      min: 0.85,
                      max: 1.3,
                      onChanged: (double v) => state.updateSettings(s.copyWith(fontScale: v)),
                    ),
                  ),
                ),
                _Row(
                  title: l.animations,
                  trailing: GlassSwitch(
                    value: s.animations,
                    onChanged: (bool v) => state.updateSettings(s.copyWith(animations: v)),
                  ),
                ),
                _Row(
                  title: l.glassQuality,
                  trailing: GlassSegmentedControl(
                    segments: <GlassSegment>[
                      GlassSegment(label: l.qualityMinimal),
                      GlassSegment(label: l.qualityStandard),
                      GlassSegment(label: l.qualityPremium),
                    ],
                    selectedIndex: s.quality.index,
                    onSegmentSelected: (int index) {
                      state.updateSettings(s.copyWith(quality: QualityChoice.values[index]));
                    },
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class BehaviorPage extends StatelessWidget {
  const BehaviorPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final AppSettings s = state.settings;
    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        return SettingsScaffold(
          title: l.chatBehavior,
          accent: accentColorOf(s.accent),
          children: <Widget>[
            _Section(
              title: l.chatBehavior,
              children: <Widget>[
                _Row(
                  title: l.streaming,
                  subtitle: l.replyLanguageNote,
                  trailing: GlassSwitch(
                    value: s.streaming,
                    onChanged: (bool v) => state.updateSettings(s.copyWith(streaming: v)),
                  ),
                ),
                _Row(
                  title: l.autoTitle,
                  trailing: GlassSwitch(
                    value: s.autoTitle,
                    onChanged: (bool v) => state.updateSettings(s.copyWith(autoTitle: v)),
                  ),
                ),
                _Row(
                  title: l.haptics,
                  trailing: GlassSwitch(
                    value: s.haptics,
                    onChanged: (bool v) => state.updateSettings(s.copyWith(haptics: v)),
                  ),
                ),
                _Row(
                  title: l.temperature,
                  subtitle: s.temperature.toStringAsFixed(2),
                  trailing: SizedBox(
                    width: 160,
                    child: GlassSlider(
                      value: s.temperature,
                      max: 1.4,
                      divisions: 28,
                      onChanged: (double v) => state.updateSettings(s.copyWith(temperature: v)),
                    ),
                  ),
                ),
                _Row(
                  title: l.maxTokens,
                  subtitle: '${s.maxTokens}',
                  trailing: SizedBox(
                    width: 160,
                    child: GlassSlider(
                      value: s.maxTokens.toDouble(),
                      min: 256,
                      max: 8192,
                      divisions: 31,
                      onChanged: (double v) =>
                          state.updateSettings(s.copyWith(maxTokens: v.round())),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class PromptsPage extends StatefulWidget {
  const PromptsPage({super.key, required this.state});

  final AppState state;

  @override
  State<PromptsPage> createState() => _PromptsPageState();
}

class _PromptsPageState extends State<PromptsPage> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.state.settings.defaultSystemPrompt);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final Color accent = accentColorOf(widget.state.settings.accent);
    return SettingsScaffold(
      title: l.defaultSystemPrompt,
      accent: accent,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Text(
            l.defaultSystemPromptHint,
            style: appText(
              size: 13,
              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ),
        GlassTextArea(
          controller: _controller,
          minLines: 8,
          maxLines: 16,
          placeholder: l.systemPromptHint,
          surfaceStyle: GlassSurfaceStyle.solid,
        ),
        const SizedBox(height: 16),
        GlassButton(
          icon: const Icon(Icons.check_rounded, size: 18),
          label: l.save,
          style: GlassButtonStyle.prominent,
          tintColor: accent,
          onTap: () async {
            await widget.state.updateSettings(
              widget.state.settings.copyWith(defaultSystemPrompt: _controller.text.trim()),
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.promptSaved)));
            }
          },
        ),
      ],
    );
  }
}

class AttachmentsPage extends StatelessWidget {
  const AttachmentsPage({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final AppSettings s = state.settings;
    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        return SettingsScaffold(
          title: l.attachments,
          accent: accentColorOf(s.accent),
          children: <Widget>[
            _Section(
              title: l.attachments,
              children: <Widget>[
                _Row(
                  title: l.imageQuality,
                  subtitle: '${s.imageQuality}%',
                  trailing: SizedBox(
                    width: 160,
                    child: GlassSlider(
                      value: s.imageQuality.toDouble(),
                      min: 40,
                      max: 100,
                      divisions: 12,
                      onChanged: (double v) =>
                          state.updateSettings(s.copyWith(imageQuality: v.round())),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class DataPage extends StatefulWidget {
  const DataPage({super.key, required this.state});

  final AppState state;

  @override
  State<DataPage> createState() => _DataPageState();
}

class _DataPageState extends State<DataPage> {
  int _bytes = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final int bytes = await widget.state.repo.storageBytes();
    if (mounted) setState(() => _bytes = bytes);
  }

  String get _size {
    if (_bytes < 1024) return '$_bytes B';
    if (_bytes < 1024 * 1024) return '${(_bytes / 1024).toStringAsFixed(1)} KB';
    return '${(_bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = accentColorOf(widget.state.settings.accent);
    return SettingsScaffold(
      title: l.data,
      accent: accent,
      children: <Widget>[
        _Section(
          title: l.storageUsed,
          children: <Widget>[
            _Row(
              title: l.storageUsed,
              subtitle: '${widget.state.conversations.length} / $l.recentChats',
              trailing: Text(_size, style: appText(size: 14, weight: FontWeight.w600, color: accent)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GlassGroupedSection(
          surfaceStyle: GlassSurfaceStyle.solid,
          children: <Widget>[
            GlassListTile(
              leading: Icon(Icons.delete_sweep_outlined, size: 20, color: scheme.error),
              title: Text(l.clearChats, style: appText(size: 15, color: scheme.error)),
              onTap: () async {
                final bool? ok = await GlassDialog.show<bool>(
                  context: context,
                  title: l.clearChats,
                  message: l.confirmClearAll,
                  actions: <GlassDialogAction>[
                    GlassDialogAction(label: l.cancel, onPressed: () => Navigator.of(context).pop(false)),
                    GlassDialogAction(
                      label: l.delete,
                      isDestructive: true,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ],
                );
                if (ok == true) {
                  await widget.state.clearAllConversations();
                  await _refresh();
                }
              },
            ),
            GlassListTile(
              leading: Icon(Icons.folder_delete_outlined, size: 20, color: scheme.error),
              title: Text(l.clearWorkspace, style: appText(size: 15, color: scheme.error)),
              onTap: () async {
                final bool? ok = await GlassDialog.show<bool>(
                  context: context,
                  title: l.clearWorkspace,
                  message: l.confirmClearWorkspace,
                  actions: <GlassDialogAction>[
                    GlassDialogAction(label: l.cancel, onPressed: () => Navigator.of(context).pop(false)),
                    GlassDialogAction(
                      label: l.delete,
                      isDestructive: true,
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ],
                );
                if (ok == true) {
                  for (final File file in widget.state.workspaceFiles) {
                    await widget.state.deleteWorkspaceFile(file.path);
                  }
                  await _refresh();
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return SettingsScaffold(
      title: l.about,
      children: <Widget>[
        const SizedBox(height: 10),
        Center(child: AppMark(size: 74, accent: scheme.primary)),
        const SizedBox(height: 16),
        Center(
          child: Text('Lumen', style: appText(size: 24, weight: FontWeight.w600, color: scheme.onSurface)),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            'v0.1.0  ·  com.sasahussein.lumen',
            style: appText(size: 12.5, color: scheme.onSurface.withValues(alpha: 0.45)),
          ),
        ),
        const SizedBox(height: 22),
        _Section(
          title: l.about,
          children: <Widget>[
            GlassListTile(
              leading: Icon(Icons.description_outlined, size: 20, color: scheme.primary),
              title: Text(l.licenses, style: appText(size: 15, color: scheme.onSurface)),
              subtitle: Text(
                'Rubik · JetBrains Mono · liquid_glass_widgets (OFL / MIT)',
                style: appText(size: 12, color: scheme.onSurface.withValues(alpha: 0.5)),
              ),
              trailing: CupertinoChevron(color: scheme.onSurface.withValues(alpha: 0.3)),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Lumen',
                applicationVersion: '0.1.0',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
