import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/voice.dart';
import '../../data/voice_notes.dart';

/// The voice self-test: it runs the same path a spoken reply and a voice note
/// take, and reports each part in words he can read. This exists because the
/// phone is the only place the answer lives.
class VoiceTestSheet extends StatefulWidget {
  const VoiceTestSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) => const VoiceTestSheet(),
    );
  }

  @override
  State<VoiceTestSheet> createState() => _VoiceTestSheetState();
}

class _VoiceTestSheetState extends State<VoiceTestSheet> {
  VoiceReport? _report;
  bool _running = true;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() => _running = true);
    final VoiceReport report = await Voice.instance.selfTest();
    if (!mounted) return;
    setState(() {
      _report = report;
      _running = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final VoiceReport? r = _report;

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
                  l.voiceTestTitle,
                  textAlign: TextAlign.center,
                  style: appText(
                    size: 16,
                    weight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 14),
                if (_running)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 26),
                    child: Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accent,
                        ),
                      ),
                    ),
                  )
                else if (r != null) ...<Widget>[
                  _Line(
                    ok: r.spoke,
                    title: l.voiceTestSpeak,
                    detail: r.spoke
                        ? l.voiceTestSpeakOk
                        : humanErrorText(r.speakError),
                  ),
                  _Line(
                    ok: r.renderWorks,
                    title: l.voiceTestRender,
                    detail: r.renderWorks
                        ? l.voiceTestRenderOk
                        : humanErrorText(r.renderError),
                  ),
                  _Line(
                    ok: r.anyArabic,
                    title: l.voiceTestArabic,
                    detail: r.arabicVoices.isEmpty
                        ? (r.anyArabic
                              ? l.voiceTestArabicYes
                              : l.voiceTestArabicNo)
                        : r.arabicVoices.take(4).join(' · '),
                  ),
                  _Line(
                    ok: r.online,
                    title: l.voiceTestOnline,
                    detail: r.online
                        ? (r.onlineError == null
                              ? l.voiceTestOnlineOk(r.onlineVoice, r.onlineLeft)
                              : humanErrorText(r.onlineError))
                        : l.voiceTestOnlineOff,
                  ),
                  _Line(
                    ok: r.bundledWorks || !r.bundled,
                    title: l.voiceTestBundled,
                    detail: r.bundled
                        ? (r.bundledWorks
                              ? l.voiceTestBundledOk
                              : humanErrorText(r.bundledError))
                        : l.voiceTestBundledOff,
                  ),
                  _Line(
                    ok: r.engines.isNotEmpty,
                    title: l.voiceTestEngine,
                    detail: r.engines.isEmpty
                        ? humanErrorText(r.enginesError)
                        : '${r.engines.first} · ${l.voiceTestChosen(r.chosen)}',
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: GestureDetector(
                          onTap: () => Voice.instance.speak(l.voiceTest),
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Center(
                              child: Text(
                                l.voiceTestHear,
                                style: appText(
                                  size: 14,
                                  weight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            final String? path = r.renderPath;
                            if (path != null) VoiceNotes.instance.play(path);
                          },
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: dark
                                    ? Palette.stroke
                                    : const Color(0x22000000),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                l.voiceTestPlayFile,
                                style: appText(
                                  size: 14,
                                  weight: FontWeight.w600,
                                  color: ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: _run,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        l.voiceTestAgain,
                        textAlign: TextAlign.center,
                        style: appText(size: 13, color: dim),
                      ),
                    ),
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

String humanErrorText(String? raw) {
  if (raw == null || raw.trim().isEmpty) return 'مفيش رد من المحرك.';
  String out = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (out.length > 160) out = '${out.substring(0, 160)}…';
  return out;
}

class _Line extends StatelessWidget {
  const _Line({required this.ok, required this.title, required this.detail});

  final bool ok;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color green = dark
        ? const Color(0xFF9BB783)
        : const Color(0xFF5C7A4A);
    final Color red = dark ? const Color(0xFFE08A7E) : const Color(0xFFB4482F);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            ok ? Icons.check_circle_rounded : Icons.error_rounded,
            size: 18,
            color: ok ? green : red,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: appText(
                    size: 14,
                    weight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: appText(size: 12.5, color: dim, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
