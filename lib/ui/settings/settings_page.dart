import 'dart:async';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../data/voice.dart';
import '../../data/voice_model.dart';
import '../../state/app_state.dart';
import '../auth/auth_page.dart';
import '../../data/auth.dart';
import '../chat_page.dart';
import '../lock_gate.dart';
import '../profile_page.dart';
import '../widgets/app_shell.dart';
import 'linked_accounts.dart';
import '../widgets/common.dart';
import 'models_page.dart';
import 'stats_page.dart';
import 'reminders_page.dart';
import 'voice_model_sheet.dart';
import 'voice_picker_sheet.dart';
import 'terminal_sheet.dart';
import 'api_keys_page.dart';
import 'capabilities_page.dart';
import 'memory_page.dart';
import '../workspace_page.dart';
import '../quran_page.dart';
import '../browser_page.dart';
import '../../data/memory_store.dart';
import '../../data/terminal_bridge.dart';
import 'voice_test_sheet.dart';
import 'settings_subpages.dart';
import 'sounds_page.dart';

/// Shared shell for settings and its sub-pages: flat warm background, slim top
/// bar with a back button, scrolling body of inset groups.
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
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return AppScaffold(
      title: Text(title),
      leading: AppIconButton(
        icon: rtl ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
        onPressed: () => Navigator.of(context).maybePop(),
        semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
      ),
      actions: actions,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 56),
        children: <Widget>[...children, const SizedBox(height: 20)],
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
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = accentColorOf(
      state.settings.accent,
      dark: Theme.of(context).brightness == Brightness.dark,
    );

    void push(Widget page) => Navigator.of(
      context,
    ).push<void>(GlassPageRoute(builder: (BuildContext context) => page));

    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        return SettingsScaffold(
          title: l.settings,
          accent: accent,
          children: <Widget>[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                decoration: BoxDecoration(
                  color: dark ? Palette.surface : Palette.surfaceLight,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: dark ? Palette.stroke : const Color(0x11000000),
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => push(ProfilePage(state: state)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: <Widget>[
                        AvatarCircle(
                          settings: state.settings,
                          accent: accent,
                          size: 46,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                state.settings.userName,
                                style: appText(
                                  size: 16,
                                  weight: FontWeight.w600,
                                  color: dark
                                      ? Palette.text
                                      : Palette.textLight,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                state.settings.userBio.isEmpty
                                    ? l.editProfile
                                    : state.settings.userBio,
                                style: appText(
                                  size: 12.5,
                                  color: dark
                                      ? Palette.textDim
                                      : Palette.textDimLight,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Directionality.of(context) == TextDirection.rtl
                              ? Icons.chevron_left_rounded
                              : Icons.chevron_right_rounded,
                          size: 20,
                          color: dark
                              ? Palette.textFaint
                              : Palette.textDimLight,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            AppGroup(
              header: l.linkedAccounts,
              children: <Widget>[
                AppRow(
                  icon: Icons.person_outline_rounded,
                  label: l.accountTitle,
                  value: state.settings.userName,
                  showChevron: true,
                  onTap: () async {
                    final AuthService auth = await AuthService.load();
                    if (!context.mounted) return;
                    if (auth.signedIn) {
                      openAccount(context, auth);
                    } else {
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              AuthPage(auth: auth),
                        ),
                      );
                    }
                  },
                ),
                LinkedAccounts(
                  store: state.links,
                  onGoogle: () async {
                    final AuthService auth = await AuthService.load();
                    if (!context.mounted) return;
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => Scaffold(
                          body: AuthPage(
                            auth: auth,
                            onSignedIn: (AuthAccount account) async {
                              await state.links.saveGoogle(account.email);
                              // Then the Gmail scope, so the models can act
                              // on mail and not only know the address.
                              final String? token = await auth.gmailAccess(
                                clientId: kGoogleClientId,
                              );
                              if (token != null) {
                                await state.links.saveGoogleToken(token);
                              }
                              if (context.mounted) {
                                Navigator.of(context).maybePop();
                              }
                            },
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            AppGroup(
              header: l.voiceRow,
              footer: l.voiceRowNote,
              children: <Widget>[
                AppRow(
                  icon: Icons.graphic_eq_rounded,
                  label: l.voiceRow,
                  value: Voice.instance.label,
                  showChevron: true,
                  onTap: () => VoicePickerSheet.show(context),
                ),
                AppRow(
                  icon: Icons.download_for_offline_outlined,
                  label: l.voiceModelTitle,
                  value: VoiceModel.instance.describe(),
                  showChevron: true,
                  onTap: () => VoiceModelSheet.show(context),
                ),
                AppRow(
                  icon: Icons.health_and_safety_outlined,
                  label: l.voiceTestTitle,
                  showChevron: true,
                  onTap: () => VoiceTestSheet.show(context),
                ),
              ],
            ),
            AppGroup(
              header: l.reminders,
              footer: l.remindersNote,
              children: <Widget>[
                AppRow(
                  icon: Icons.alarm_rounded,
                  label: l.reminders,
                  value: state.reminders.isEmpty
                      ? '0'
                      : '${state.reminders.length}',
                  showChevron: true,
                  onTap: () => push(RemindersPage(state: state)),
                ),
              ],
            ),
            AppGroup(
              header: l.appearance,
              children: <Widget>[
                AppRow(
                  icon: Icons.palette_outlined,
                  label: l.appearance,
                  value: _themeLabel(l, state.settings.themeMode),
                  showChevron: true,
                  onTap: () => push(AppearancePage(state: state)),
                ),
                AppRow(
                  icon: Icons.tune_rounded,
                  label: l.chatBehavior,
                  showChevron: true,
                  onTap: () => push(BehaviorPage(state: state)),
                ),
                AppRow(
                  icon: Icons.notes_rounded,
                  label: l.defaultSystemPrompt,
                  showChevron: true,
                  onTap: () => push(PromptsPage(state: state)),
                ),
                AppRow(
                  icon: Icons.image_outlined,
                  label: l.attachments,
                  value: l.percent(state.settings.imageQuality),
                  showChevron: true,
                  onTap: () => push(AttachmentsPage(state: state)),
                ),
              ],
            ),
            AppGroup(
              header: l.chatSection,
              children: <Widget>[
                AppRow(
                  icon: Icons.psychology_alt_outlined,
                  label: l.effortRow,
                  value: _effortLabel(l, state.settings.maxTokens),
                  showChevron: true,
                  onTap: () {
                    final int wrapped =
                        (_effortIndex(state.settings.maxTokens) + 1) % 3;
                    state.updateSettings(
                      state.settings.copyWith(
                        maxTokens: wrapped == 0
                            ? 800
                            : (wrapped == 1 ? 2048 : 4096),
                      ),
                    );
                  },
                ),
                AppRow(
                  icon: Icons.public_rounded,
                  label: l.browserRow,
                  showChevron: true,
                  onTap: () => push(BrowserPage(state: state)),
                ),
                AppRow(
                  icon: Icons.menu_book_rounded,
                  label: l.quranRow,
                  showChevron: true,
                  onTap: () => push(const QuranPage()),
                ),
                AppRow(
                  icon: Icons.auto_awesome_outlined,
                  label: l.memoryRow,
                  value: l.num(MemoryStore.instance.notes.length),
                  showChevron: true,
                  onTap: () => push(const MemoryPage()),
                ),
                AppRow(
                  icon: Icons.vpn_key_outlined,
                  label: l.apiKeysTitle,
                  showChevron: true,
                  onTap: () => push(ApiKeysPage(state: state)),
                ),
                AppRow(
                  icon: Icons.grid_view_rounded,
                  label: l.capTitle,
                  showChevron: true,
                  onTap: () => push(
                    CapabilitiesPage(
                      onPick: (String text) {
                        final Conversation conv = state.createConversation();
                        conv.draft = text;
                        unawaited(state.saveConversation(conv));
                        push(ChatPage(state: state, conversationId: conv.id));
                      },
                    ),
                  ),
                ),
                AppRow(
                  icon: Icons.terminal_rounded,
                  label: l.terminalRow,
                  value: TerminalBridge.instance.running
                      ? (TerminalBridge.instance.linked
                            ? l.terminalLinkedShort
                            : l.terminalWaitingShort)
                      : l.terminalOff,
                  showChevron: true,
                  onTap: () => TerminalSheet.show(
                    context,
                    settings: state.settings,
                    onSettings: (AppSettings next) =>
                        state.updateSettings(next),
                  ),
                ),
                AppRow(
                  icon: Icons.bolt_rounded,
                  label: l.quickCommands,
                  value: l.quickCommandsCount(_commandBodies(l).length),
                  showChevron: true,
                  onTap: () => _showCommands(context, l),
                ),
              ],
            ),
            AppGroup(
              header: l.models,
              children: <Widget>[
                AppRow(
                  icon: Icons.memory_rounded,
                  label: state.activeProvider.name,
                  value: state.activeProvider.model,
                  showChevron: true,
                  onTap: () => push(ModelsPage(state: state)),
                ),
              ],
            ),
            AppGroup(
              header: l.statistics,
              children: <Widget>[
                AppRow(
                  icon: Icons.insights_rounded,
                  label: l.statistics,
                  value: l.num(state.conversations.length),
                  showChevron: true,
                  onTap: () => push(StatsPage(state: state)),
                ),
              ],
            ),
            AppGroup(
              header: l.appLock,
              children: <Widget>[
                AppRow(
                  icon: Icons.lock_outline_rounded,
                  label: l.appLock,
                  showChevron: true,
                  onTap: () => openLockSettings(context),
                ),
              ],
            ),
            AppGroup(
              header: l.data,
              children: <Widget>[
                AppRow(
                  icon: Icons.storage_rounded,
                  label: l.data,
                  showChevron: true,
                  onTap: () => push(DataPage(state: state)),
                ),
                AppRow(
                  icon: Icons.folder_open_rounded,
                  label: l.workspace,
                  showChevron: true,
                  onTap: () => push(WorkspacePage(state: state)),
                ),
                AppRow(
                  icon: Icons.volume_up_outlined,
                  label: l.sounds,
                  showChevron: true,
                  onTap: () => push(const SoundsPage()),
                ),
              ],
            ),
            AppGroup(
              header: l.about,
              children: <Widget>[
                AppRow(
                  icon: Icons.info_outline_rounded,
                  label: l.about,
                  value: '0.1.0',
                  showChevron: true,
                  onTap: () => push(const AboutPage()),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  String _themeLabel(L10n l, ThemeMode mode) {
    switch (mode) {
      case ThemeMode.dark:
        return l.darkMode;
      case ThemeMode.light:
        return l.lightMode;
      case ThemeMode.system:
        return l.systemMode;
    }
  }
}

int _effortIndex(int maxTokens) {
  if (maxTokens <= 1024) return 0;
  if (maxTokens <= 2560) return 1;
  return 2;
}

String _effortLabel(L10n l, int maxTokens) {
  final int i = _effortIndex(maxTokens);
  return i == 0 ? l.effortFast : (i == 1 ? l.effortBalanced : l.effortDeep);
}

/// The quick commands, shown here so they stay findable without the chips he
/// did not want in the field. Typing / in the composer still opens the same
/// list in place.
List<String> _commandBodies(L10n l) => <String>[
  l.cmdRemindBody,
  l.cmdSearchBody,
  l.cmdVoiceBody,
  l.cmdCodeBody,
  l.cmdSummarizeBody,
];

Future<void> _showCommands(BuildContext context, L10n l) {
  final bool dark = Theme.of(context).brightness == Brightness.dark;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: dark ? Palette.surface : Palette.surfaceLight,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              l.quickCommands,
              style: appText(
                size: 16,
                weight: FontWeight.w700,
                color: dark ? Palette.text : Palette.textLight,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l.quickCommandsHint,
              style: appText(
                size: 12.5,
                color: dark ? Palette.textDim : Palette.textDimLight,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 14),
            for (final String body in _commandBodies(l))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: <Widget>[
                    Text(
                      '/',
                      style: appText(
                        size: 13,
                        weight: FontWeight.w700,
                        color: dark ? Palette.textDim : Palette.textDimLight,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        body.trim(),
                        style: appText(
                          size: 13.5,
                          color: dark ? Palette.text : Palette.textLight,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
