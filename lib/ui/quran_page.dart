import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/app_settings.dart';
import '../../core/errors.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../data/quran_progress.dart';
import 'quran_reader_page.dart';

/// The 114 surahs, in order, with the recitation of Mishary al-Afasy. Playback
/// streams from the free Quran CDN; a surah he saves is kept on the phone and
/// plays with no connection after that.
class QuranPage extends StatefulWidget {
  const QuranPage({super.key});

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  final AudioPlayer _player = AudioPlayer();
  final TextEditingController _search = TextEditingController();

  int? _playing;
  QuranMark? _mark;
  bool _busy = false;
  String? _error;
  final Set<int> _saved = <int>{};

  static const List<String> _names = <String>[
    'الفاتحة',
    'البقرة',
    'آل عمران',
    'النساء',
    'المائدة',
    'الأنعام',
    'الأعراف',
    'الأنفال',
    'التوبة',
    'يونس',
    'هود',
    'يوسف',
    'الرعد',
    'إبراهيم',
    'الحجر',
    'النحل',
    'الإسراء',
    'الكهف',
    'مريم',
    'طه',
    'الأنبياء',
    'الحج',
    'المؤمنون',
    'النور',
    'الفرقان',
    'الشعراء',
    'النمل',
    'القصص',
    'العنكبوت',
    'الروم',
    'لقمان',
    'السجدة',
    'الأحزاب',
    'سبأ',
    'فاطر',
    'يس',
    'الصافات',
    'ص',
    'الزمر',
    'غافر',
    'فصلت',
    'الشورى',
    'الزخرف',
    'الدخان',
    'الجاثية',
    'الأحقاف',
    'محمد',
    'الفتح',
    'الحجرات',
    'ق',
    'الذاريات',
    'الطور',
    'النجم',
    'القمر',
    'الرحمن',
    'الواقعة',
    'الحديد',
    'المجادلة',
    'الحشر',
    'الممتحنة',
    'الصف',
    'الجمعة',
    'المنافقون',
    'التغابن',
    'الطلاق',
    'التحريم',
    'الملك',
    'القلم',
    'الحاقة',
    'المعارج',
    'نوح',
    'الجن',
    'المزمل',
    'المدثر',
    'القيامة',
    'الإنسان',
    'المرسلات',
    'النبأ',
    'النازعات',
    'عبس',
    'التكوير',
    'الانفطار',
    'المطففين',
    'الانشقاق',
    'البروج',
    'الطارق',
    'الأعلى',
    'الغاشية',
    'الفجر',
    'البلد',
    'الشمس',
    'الليل',
    'الضحى',
    'الشرح',
    'التين',
    'العلق',
    'القدر',
    'البينة',
    'الزلزلة',
    'العاديات',
    'القارعة',
    'التكاثر',
    'العصر',
    'الهمزة',
    'الفيل',
    'قريش',
    'الماعون',
    'الكوثر',
    'الكافرون',
    'النصر',
    'المسد',
    'الإخلاص',
    'الفلق',
    'الناس',
  ];

  @override
  void initState() {
    super.initState();
    _loadSaved();
    _loadMark();
    _player.playerStateStream.listen((PlayerState s) {
      if (!mounted) return;
      if (s.processingState == ProcessingState.completed) {
        setState(() => _playing = null);
      }
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<Directory> _dir() async {
    final Directory docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/quran')..createSync(recursive: true);
  }

  Future<void> _loadSaved() async {
    try {
      final Directory dir = await _dir();
      final Set<int> saved = <int>{};
      for (int i = 1; i <= _names.length; i++) {
        if (File('${dir.path}/$i.mp3').existsSync()) saved.add(i);
      }
      if (mounted) setState(() => _saved.addAll(saved));
    } catch (_) {
      // No storage in a test or before the first save: the list still works.
    }
  }

  /// Opens a surah, from the top or from the ayah he stopped at, and picks the
  /// mark up again when he comes back.
  Future<void> _openReader(int surah, int? fromAyah) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => QuranReaderPage(
          number: surah,
          name: _names[surah - 1],
          fromAyah: fromAyah,
        ),
      ),
    );
    await _loadMark();
  }

  Future<void> _loadMark() async {
    final QuranMark? mark = await QuranProgress.instance.load();
    if (!mounted) return;
    setState(() => _mark = mark);
  }

  static String remoteUrl(int n) =>
      'https://cdn.islamic.network/quran/audio-surah/128/ar.alafasy/$n.mp3';

  Future<void> _toggle(int n) async {
    if (_playing == n) {
      await _player.pause();
      setState(() => _playing = null);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final Directory dir = await _dir();
      final File local = File('${dir.path}/$n.mp3');
      final String source = local.existsSync() ? local.path : remoteUrl(n);
      await _player.stop();
      await _player.setUrl(source);
      await _player.play();
      if (mounted) setState(() => _playing = n);
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download(int n) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final Directory dir = await _dir();
      final File target = File('${dir.path}/$n.mp3');
      final HttpClient client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 25);
      try {
        final HttpClientRequest req = await client.getUrl(
          Uri.parse(remoteUrl(n)),
        );
        final HttpClientResponse res = await req.close();
        if (res.statusCode != 200) {
          throw HttpException('HTTP ${res.statusCode}');
        }
        final IOSink sink = target.openWrite();
        await res.pipe(sink);
      } finally {
        client.close(force: true);
      }
      if (mounted) setState(() => _saved.add(n));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final String q = _search.text.trim();
    final List<int> shown = <int>[
      for (int i = 1; i <= _names.length; i++)
        if (q.isEmpty || _names[i - 1].contains(q)) i,
    ];

    return Scaffold(
      backgroundColor: dark ? Palette.bg : const Color(0xFFF4F3EE),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          l.quranTitle,
          style: appText(size: 17, weight: FontWeight.w700, color: ink),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            if (_mark != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: GestureDetector(
                  onTap: () => _openReader(_mark!.surah, _mark!.ayah),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: accent.withValues(alpha: 0.30)),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.bookmark_rounded, size: 17, color: accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                l.quranContinue,
                                style: appText(
                                  size: 13.5,
                                  weight: FontWeight.w600,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'سورة ${_names[_mark!.surah - 1]} · '
                                '${l.quranAyah} ${l.num(_mark!.ayah)}',
                                style: appText(size: 12, color: dim),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_left_rounded, size: 18, color: dim),
                      ],
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: appText(size: 14, color: ink),
                decoration: InputDecoration(
                  hintText: l.quranSearch,
                  hintStyle: appText(size: 14, color: dim),
                  prefixIcon: Icon(Icons.search_rounded, size: 18, color: dim),
                  filled: true,
                  fillColor: dark ? Palette.surface : Palette.surfaceLight,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  l.quranFailed,
                  style: appText(size: 12, color: const Color(0xFFB4482F)),
                ),
              ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                itemCount: shown.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (BuildContext context, int i) {
                  final int n = shown[i];
                  final bool playing = _playing == n;
                  return Container(
                    padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                    decoration: BoxDecoration(
                      color: playing
                          ? accent.withValues(alpha: 0.1)
                          : (dark ? Palette.surface : Palette.surfaceLight),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: playing
                            ? accent.withValues(alpha: 0.4)
                            : (dark ? Palette.stroke : const Color(0x11000000)),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Text(
                            '\u2066${arabicDigits(n)}\u2069',
                            style: appText(
                              size: 11.5,
                              weight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            onTap: () => _openReader(n, null),
                            child: Text(
                              _names[n - 1],
                              style: appText(
                                size: 15,
                                weight: playing
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: playing ? accent : ink,
                              ),
                            ),
                          ),
                        ),
                        if (_saved.contains(n))
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Icon(
                              Icons.download_done_rounded,
                              size: 15,
                              color: dim,
                            ),
                          ),
                        IconButton(
                          onPressed: _busy ? null : () => _download(n),
                          icon: Icon(
                            Icons.download_outlined,
                            size: 18,
                            color: dim,
                          ),
                        ),
                        InkWell(
                          onTap: _busy ? null : () => _toggle(n),
                          borderRadius: BorderRadius.circular(11),
                          child: Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: playing
                                  ? accent
                                  : accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 19,
                              color: playing
                                  ? (dark
                                        ? const Color(0xFF141311)
                                        : Colors.white)
                                  : accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
