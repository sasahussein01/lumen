import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../core/app_settings.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/quran_text.dart';

/// One surah, readable, with the recitation following the ayah he taps. The
/// words come from alquran.cloud and are cached on the phone; the recitation
/// streams from the Quran CDN by ayah number.
class QuranReaderPage extends StatefulWidget {
  const QuranReaderPage({
    super.key,
    required this.number,
    required this.name,
  });

  final int number;
  final String name;

  @override
  State<QuranReaderPage> createState() => _QuranReaderPageState();
}

class _QuranReaderPageState extends State<QuranReaderPage> {
  final AudioPlayer _player = AudioPlayer();
  List<Ayah> _ayahs = <Ayah>[];
  bool _loading = true;
  bool _failed = false;
  int? _playing;

  @override
  void initState() {
    super.initState();
    _load();
    _player.playerStateStream.listen((PlayerState s) {
      if (!mounted) return;
      if (s.processingState == ProcessingState.completed) {
        setState(() => _playing = null);
      }
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final List<Ayah> ayahs = await QuranText.instance.surah(widget.number);
    if (!mounted) return;
    setState(() {
      _ayahs = ayahs;
      _loading = false;
      _failed = ayahs.isEmpty;
    });
  }

  Future<void> _play(Ayah ayah) async {
    if (_playing == ayah.globalNumber) {
      await _player.pause();
      if (mounted) setState(() => _playing = null);
      return;
    }
    try {
      await _player.setUrl(
        'https://cdn.islamic.network/quran/audio/128/ar.alafasy/'
        '${ayah.globalNumber}.mp3',
      );
      await _player.play();
      if (mounted) setState(() => _playing = ayah.globalNumber);
    } catch (_) {
      if (mounted) setState(() => _playing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

    return Scaffold(
      backgroundColor: dark ? Palette.bg : const Color(0xFFF4F3EE),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          widget.name,
          style: appText(size: 17, weight: FontWeight.w700, color: ink),
        ),
      ),
      body: SafeArea(
        top: false,
        child: _loading
            ? Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accent,
                  ),
                ),
              )
            : _failed
            ? Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  l.quranTextFailed,
                  style: appText(size: 13, color: dim, height: 1.6),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                itemCount: _ayahs.length,
                separatorBuilder: (BuildContext context, int i) =>
                    const SizedBox(height: 14),
                itemBuilder: (BuildContext context, int i) {
                  final Ayah ayah = _ayahs[i];
                  final bool playing = _playing == ayah.globalNumber;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _play(ayah),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Container(
                                width: 26,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: playing
                                      ? accent
                                      : accent.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  '\u2066${arabicDigits(ayah.numberInSurah)}\u2069',
                                  style: appText(
                                    size: 11,
                                    weight: FontWeight.w700,
                                    color: playing
                                        ? (dark
                                            ? const Color(0xFF141311)
                                            : Colors.white)
                                        : accent,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 17,
                                color: playing ? accent : dim,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ayah.text,
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: appSerif(
                              size: 21,
                              weight: FontWeight.w400,
                              color: playing ? accent : ink,
                              height: 1.9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
