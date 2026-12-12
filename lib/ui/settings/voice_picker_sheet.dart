import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/egyptian_voice.dart';

/// The four Egyptian voices, each with a name he recognises and a button that
/// plays it. A sample is synthesised once per voice and then replayed from
/// disk, so trying all four costs four requests in total and nothing after
/// that.
class VoicePickerSheet extends StatefulWidget {
  const VoicePickerSheet({super.key});

  static const String sampleLine =
      'أهلاً يا مصطفى، أنا الصوت الجديد. قولي إيه رأيك، عاجبك ولا لأ؟';

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) => const VoicePickerSheet(),
    );
  }

  @override
  State<VoicePickerSheet> createState() => _VoicePickerSheetState();
}

class _VoicePickerSheetState extends State<VoicePickerSheet> {
  String? _playing;
  int _left = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final int left = await EgyptianVoice.instance.leftToday();
    if (mounted) setState(() => _left = left);
  }

  Future<void> _play(EgyptianVoiceOption v) async {
    setState(() => _playing = v.id);
    await EgyptianVoice.instance.speak(
      VoicePickerSheet.sampleLine,
      voiceOverride: v.id,
    );
    if (!mounted) return;
    setState(() => _playing = null);
    await _refresh();
  }

  Future<void> _pick(EgyptianVoiceOption v) async {
    await EgyptianVoice.instance.choose(v.id);
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final bool configured = EgyptianVoice.instance.configured;
    final String current = EgyptianVoice.instance.voiceId;

    return Material(
      type: MaterialType.transparency,
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
                const SizedBox(height: 16),
                Text(
                  l.voicePickerTitle,
                  textAlign: TextAlign.center,
                  style: appText(
                    size: 16,
                    weight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  configured ? l.voicePickerBody : l.voicePickerNoKey,
                  textAlign: TextAlign.center,
                  style: appText(size: 12.5, color: dim, height: 1.5),
                ),
                const SizedBox(height: 16),
                for (final EgyptianVoiceOption v in EgyptianVoice.voices)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _VoiceRow(
                      option: v,
                      selected: v.id == current,
                      playing: _playing == v.id,
                      enabled: configured,
                      accent: accent,
                      onPlay: () => _play(v),
                      onPick: () => _pick(v),
                    ),
                  ),
                if (configured) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  _left > 0 ? l.voiceLeftToday(_left) : l.voiceLeftNone,
                  textAlign: TextAlign.center,
                  style: appText(size: 11.5, color: dim, height: 1.5),
                ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VoiceRow extends StatelessWidget {
  const _VoiceRow({
    required this.option,
    required this.selected,
    required this.playing,
    required this.enabled,
    required this.accent,
    required this.onPlay,
    required this.onPick,
  });

  final EgyptianVoiceOption option;
  final bool selected;
  final bool playing;
  final bool enabled;
  final Color accent;
  final VoidCallback onPlay;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    return GestureDetector(
      onTap: enabled ? onPick : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: dark ? Palette.surface : Palette.surfaceLight,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? accent.withValues(alpha: 0.55)
                : (dark ? Palette.stroke : const Color(0x11000000)),
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: selected ? accent : dim.withValues(alpha: 0.5),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    option.name,
                    style: appText(
                      size: 14.5,
                      weight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    option.note,
                    style: appText(size: 12, color: dim, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: enabled ? onPlay : null,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: playing ? 0.26 : 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      playing
                          ? Icons.graphic_eq_rounded
                          : Icons.play_arrow_rounded,
                      size: 15,
                      color: accent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      l.voicePlayOne,
                      style: appText(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
