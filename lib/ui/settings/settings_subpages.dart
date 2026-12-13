import 'dart:io';

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/build_info.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import '../widgets/app_shell.dart';
import '../widgets/common.dart';
import 'settings_page.dart';
import 'licenses_page.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../data/prayer_alerts.dart';
import '../../data/reminders.dart';

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = Theme.of(context).colorScheme.primary;
    // A number on an Arabic page reads as unfinished in Latin digits, so the
    // value goes through the same formatter as every other count in the app.
    final String shown = L10nScope.of(context).measured(valueLabel);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: appText(
                    size: 15,
                    color: dark ? Palette.text : Palette.textLight,
                  ),
                ),
              ),
              Text(
                shown,
                style: appText(
                  size: 13.5,
                  color: dark ? Palette.textDim : Palette.textDimLight,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 3,
              activeTrackColor: accent,
              inactiveTrackColor: dark
                  ? Palette.surfaceAlt
                  : const Color(0xFFE4DED6),
              thumbColor: accent,
              tickMarkShape: SliderTickMarkShape.noTickMark,
              overlayShape: SliderComponentShape.noOverlay,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: appText(
                    size: 15,
                    color: dark ? Palette.text : Palette.textLight,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: dark ? const Color(0xFF17150F) : Colors.white,
            activeTrackColor: accent,
            inactiveThumbColor: dark ? Palette.textDim : Colors.white,
            inactiveTrackColor: dark
                ? Palette.surfaceAlt
                : const Color(0xFFE4DED6),
          ),
        ],
      ),
    );
  }
}

/// One line of plain truth under a row, when a setting cannot do exactly what
/// its name suggests on this phone.
class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
      child: Text(
        text,
        style: appText(
          size: 11.5,
          color: dark ? Palette.textDim : Palette.textDimLight,
          height: 1.5,
        ),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.labels,
    required this.index,
    required this.onSelect,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: List<Widget>.generate(labels.length, (int i) {
          final bool active = i == index;
          return Expanded(
            child: GestureDetector(
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: active
                      ? accent
                      : (dark ? Palette.surfaceAlt : const Color(0xFFEFEAE3)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    labels[i],
                    style: appText(
                      size: 13,
                      weight: active ? FontWeight.w600 : FontWeight.w400,
                      color: active
                          ? (dark ? const Color(0xFF17150F) : Colors.white)
                          : (dark ? Palette.textDim : Palette.textDimLight),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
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
    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        return SettingsScaffold(
          title: l.appearance,
          accent: accentColorOf(
            s.accent,
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
          children: <Widget>[
            AppGroup(
              header: l.themeMode,
              children: <Widget>[
                _Segmented(
                  labels: <String>[l.systemMode, l.lightMode, l.darkMode],
                  index: s.themeMode.index,
                  onSelect: (int i) => state.updateSettings(
                    s.copyWith(themeMode: ThemeMode.values[i]),
                  ),
                ),
              ],
            ),
            AppGroup(
              header: l.language,
              children: <Widget>[
                _Segmented(
                  labels: <String>[
                    l.systemLanguage,
                    l.arabicLabel,
                    l.englishLabel,
                  ],
                  index: s.language == 'ar' ? 1 : (s.language == 'en' ? 2 : 0),
                  onSelect: (int i) => state.updateSettings(
                    s.copyWith(
                      language: i == 1 ? 'ar' : (i == 2 ? 'en' : 'system'),
                    ),
                  ),
                ),
              ],
            ),
            AppGroup(
              header: l.accent,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  child: Row(
                    children: AccentChoice.values.map((AccentChoice choice) {
                      final Color c = accentColorOf(
                        choice,
                        dark: Theme.of(context).brightness == Brightness.dark,
                      );
                      final bool selected = choice == s.accent;
                      return Padding(
                        padding: const EdgeInsetsDirectional.only(end: 14),
                        child: GestureDetector(
                          onTap: () =>
                              state.updateSettings(s.copyWith(accent: choice)),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: selected
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 17,
                                    color: Color(0xFF17150F),
                                  )
                                : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            AppGroup(
              header: l.fontSize,
              children: <Widget>[
                _SliderRow(
                  label: l.fontSize,
                  valueLabel: '${(s.fontScale * 100).round()}%',
                  value: s.fontScale,
                  min: 0.85,
                  max: 1.3,
                  onChanged: (double v) =>
                      state.updateSettings(s.copyWith(fontScale: v)),
                ),
                _SwitchRow(
                  label: l.animations,
                  value: s.animations,
                  onChanged: (bool v) =>
                      state.updateSettings(s.copyWith(animations: v)),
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
          accent: accentColorOf(
            s.accent,
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
          children: <Widget>[
            AppGroup(
              header: l.chatBehavior,
              children: <Widget>[
                _SwitchRow(
                  label: l.streaming,
                  value: s.streaming,
                  onChanged: (bool v) =>
                      state.updateSettings(s.copyWith(streaming: v)),
                ),
                _SwitchRow(
                  label: l.autoTitle,
                  value: s.autoTitle,
                  onChanged: (bool v) =>
                      state.updateSettings(s.copyWith(autoTitle: v)),
                ),
                _SwitchRow(
                  label: l.haptics,
                  value: s.haptics,
                  onChanged: (bool v) =>
                      state.updateSettings(s.copyWith(haptics: v)),
                ),
                _SwitchRow(
                  label: l.speakReplies,
                  value: s.speakReplies,
                  onChanged: (bool v) =>
                      state.updateSettings(s.copyWith(speakReplies: v)),
                ),
                _SwitchRow(
                  label: l.prayerAlerts,
                  value: s.prayerAlerts,
                  onChanged: (bool v) async {
                    // Ask for the two grants before anything is scheduled, so
                    // the switch can tell the truth about what it will do.
                    if (v) await ReminderService.instance.askPermissions();
                    await PrayerAlerts.instance.setEnabled(v);
                    await state.updateSettings(s.copyWith(prayerAlerts: v));
                  },
                ),
                if (s.prayerAlerts && !ReminderService.instance.exactAllowed)
                  _NoteRow(text: l.alertsMayBeLate),
                _SliderRow(
                  label: l.temperature,
                  valueLabel: s.temperature.toStringAsFixed(2),
                  value: s.temperature,
                  min: 0,
                  max: 1.4,
                  divisions: 28,
                  onChanged: (double v) =>
                      state.updateSettings(s.copyWith(temperature: v)),
                ),
                _SliderRow(
                  label: l.maxTokens,
                  valueLabel: '${s.maxTokens}',
                  value: s.maxTokens.toDouble(),
                  min: 256,
                  max: 8192,
                  divisions: 31,
                  onChanged: (double v) =>
                      state.updateSettings(s.copyWith(maxTokens: v.round())),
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
  late final TextEditingController _controller = TextEditingController(
    text: widget.state.settings.defaultSystemPrompt,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = accentColorOf(
      widget.state.settings.accent,
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    return SettingsScaffold(
      title: l.defaultSystemPrompt,
      accent: accent,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Text(
            l.defaultSystemPromptHint,
            style: appText(
              size: 13,
              color: dark ? Palette.textDim : Palette.textDimLight,
            ),
          ),
        ),
        AppGroup(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _controller,
                minLines: 7,
                maxLines: 14,
                style: appText(
                  size: 14.5,
                  color: dark ? Palette.text : Palette.textLight,
                  height: 1.5,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  hintText: l.systemPromptHint,
                  hintStyle: appText(
                    size: 14,
                    color: dark ? Palette.textFaint : Palette.textDimLight,
                  ),
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
          child: GestureDetector(
            onTap: () async {
              await widget.state.updateSettings(
                widget.state.settings.copyWith(
                  defaultSystemPrompt: _controller.text.trim(),
                ),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(l.promptSaved)));
              }
            },
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: Text(
                  l.save,
                  style: appText(
                    size: 15,
                    weight: FontWeight.w600,
                    color: dark ? const Color(0xFF17150F) : Colors.white,
                  ),
                ),
              ),
            ),
          ),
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
          accent: accentColorOf(
            s.accent,
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
          children: <Widget>[
            AppGroup(
              header: l.attachments,
              children: <Widget>[
                _SliderRow(
                  label: l.imageQuality,
                  valueLabel: '${s.imageQuality}%',
                  value: s.imageQuality.toDouble(),
                  min: 40,
                  max: 100,
                  divisions: 12,
                  onChanged: (double v) =>
                      state.updateSettings(s.copyWith(imageQuality: v.round())),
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

  Future<bool> _confirm(String title, String message) async {
    final L10n l = L10nScope.of(context);
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    return SettingsScaffold(
      title: l.data,
      accent: accentColorOf(
        widget.state.settings.accent,
        dark: Theme.of(context).brightness == Brightness.dark,
      ),
      children: <Widget>[
        AppGroup(
          // The row underneath already says what it counts, so the header says
          // where it lives instead of repeating the row's words.
          header: l.onDevice,
          children: <Widget>[
            AppRow(
              icon: Icons.storage_rounded,
              label: l.storageUsed,
              value: l.size(_bytes),
            ),
            AppRow(
              icon: Icons.forum_outlined,
              label: l.recentChats,
              value: l.chatsCount(widget.state.conversations.length),
            ),
          ],
        ),
        AppGroup(
          children: <Widget>[
            AppRow(
              icon: Icons.delete_sweep_outlined,
              label: l.clearChats,
              destructive: true,
              onTap: () async {
                if (await _confirm(l.clearChats, l.confirmClearAll)) {
                  await widget.state.clearAllConversations();
                  await _refresh();
                }
              },
            ),
            AppRow(
              icon: Icons.folder_delete_outlined,
              label: l.clearWorkspace,
              destructive: true,
              onTap: () async {
                if (await _confirm(l.clearWorkspace, l.confirmClearWorkspace)) {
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
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return SettingsScaffold(
      title: l.about,
      children: <Widget>[
        const SizedBox(height: 26),
        Center(
          child: AppMark(
            size: 72,
            accent: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Text(
            'Lumen',
            style: appText(
              size: 22,
              weight: FontWeight.w600,
              color: dark ? Palette.text : Palette.textLight,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: Text(
            '0.1.0  ·  com.sasahussein.lumen',
            style: appText(
              size: 12.5,
              color: dark ? Palette.textFaint : Palette.textDimLight,
            ),
          ),
        ),
        if (kBuildStamp.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Center(
            child: Text(
              // The sha is Latin inside an Arabic sentence, so it is isolated
              // to keep the word order from flipping around it.
              'بناء \u2066$kBuildStamp\u2069',
              style: appText(
                size: 12,
                color: dark ? Palette.textFaint : Palette.textDimLight,
              ),
            ),
          ),
        ],
        AppGroup(
          header: l.credits,
          children: <Widget>[
            AppRow(
              icon: Icons.person_outline_rounded,
              label: l.madeBy,
              value: 'ديشا',
            ),
            AppRow(
              icon: Icons.send_rounded,
              label: l.telegram,
              // The handle is Latin inside an Arabic list, so it is isolated
              // to keep the @ from jumping to the wrong end of the line.
              value: '\u2066@Mostafa_Desha1\u2069',
              showChevron: true,
              onTap: () => launchUrl(
                Uri.parse('https://t.me/Mostafa_Desha1'),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ],
        ),
        AppGroup(
          header: l.about,
          footer: 'IBM Plex Sans Arabic · IBM Plex Sans · JetBrains Mono',
          children: <Widget>[
            AppRow(
              icon: Icons.description_outlined,
              label: l.licenses,
              value: 'OFL / MIT',
              showChevron: true,
              onTap: () => Navigator.of(context).push(
                GlassPageRoute(
                  builder: (BuildContext context) => const LicensesPage(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
