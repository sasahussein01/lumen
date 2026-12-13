import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';

import 'bundled_voice.dart';
import 'egyptian_voice.dart';

/// Speaking replies out loud, on the device, offline, with no key and no
/// limits. The Egyptian character comes from two places: the words the model
/// writes (the prompt asks for Cairene) and a rate slower than the engine's
/// default, so it does not rattle through the sentence.
///
/// The voice itself is the phone's own Arabic engine. Where the device has an
/// ar-EG voice that is the one used; otherwise the plain Arabic one, which
/// reads the same words in standard pronunciation.
class Voice {
  Voice._();

  static final Voice instance = Voice._();

  final FlutterTts _tts = FlutterTts();

  bool _ready = false;
  String? _language;
  bool _speaking = false;
  bool _bundled = false;

  bool get speaking => _speaking;

  /// The words being spoken right now, so the screen can show which reply is
  /// talking and offer to stop it. Null when nothing is speaking.
  final ValueNotifier<String?> speakingText = ValueNotifier<String?>(null);

  /// The locale actually in use, for the settings line: ar-EG when the phone
  /// has it, otherwise whatever Arabic it does have.
  String get language => _language ?? 'ar';

  bool get egyptian => language.toLowerCase().startsWith('ar-eg');

  /// True when the downloaded voice is the one speaking.
  bool get bundled => _bundled;

  /// The Egyptian voice over the network, when this build has a key for it.
  bool get online => EgyptianVoice.instance.configured;

  /// What the settings row shows: the voice that is actually in use, in the
  /// order the app tries them.
  String get label {
    if (online) return 'مصري · ${EgyptianVoice.instance.option.name}';
    if (_bundled) return 'Lumen · kareem';
    return language;
  }

  Future<void> init() async {
    if (_ready) return;
    // The downloaded voice comes first when it is there; the phone voice stays
    // initialised underneath it, because a silent app is worse than a
    // different voice.
    _bundled = await BundledVoice.instance.ensure();
    try {
      String chosen = 'ar';
      try {
        final Object? raw = await _tts.getLanguages;
        if (raw is List) {
          final List<String> langs = raw
              .map((Object? e) => e.toString().replaceAll('_', '-'))
              .toList();
          final String eg = langs.firstWhere(
            (String l) => l.toLowerCase().startsWith('ar-eg'),
            orElse: () => '',
          );
          if (eg.isNotEmpty) {
            chosen = eg;
          } else {
            final String anyAr = langs.firstWhere(
              (String l) => l.toLowerCase().startsWith('ar'),
              orElse: () => '',
            );
            if (anyAr.isNotEmpty) chosen = anyAr;
          }
        }
      } catch (_) {}
      await _tts.setLanguage(chosen);
      // Slower than default on purpose: the default Arabic rate is brisk and
      // sounds like a reader, not a person talking to him.
      await _tts.setSpeechRate(0.45);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      _tts.setCompletionHandler(() {
        _speaking = false;
        speakingText.value = null;
      });
      _tts.setCancelHandler(() {
        _speaking = false;
        speakingText.value = null;
      });
      _tts.setErrorHandler((Object? _) {
        _speaking = false;
        speakingText.value = null;
      });
      _language = chosen;
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  Future<void> speak(String text) async {
    final String clean = speakable(text);
    if (clean.isEmpty) return;
    await init();
    // The Egyptian voice first: it is the one that sounds like a person from
    // Cairo. The bundled model is next, and the phone's own voice last, so a
    // reply is spoken even with no connection and no download.
    speakingText.value = clean;
    if (online && await EgyptianVoice.instance.speak(clean)) return;
    if (_bundled) {
      final bool spoke = await BundledVoice.instance.speak(clean);
      if (spoke) return;
    }
    await _tts.stop();
    _speaking = true;
    await _tts.speak(clean);
  }

  /// Picks up a model that was just downloaded, without restarting the app.
  Future<void> reload() async {
    BundledVoice.instance.reset();
    _bundled = await BundledVoice.instance.ensure();
  }

  /// Runs the whole path the way a reply does and reports what happened in
  /// words, so a phone where the voice is silent can be diagnosed from the
  /// phone itself instead of guessed at.
  Future<VoiceReport> selfTest() async {
    final VoiceReport report = VoiceReport();
    await init();
    report.chosen = language;
    report.bundled = _bundled;
    report.engine = label;
    report.bundledError = BundledVoice.instance.error;
    report.online = online;
    report.onlineVoice = EgyptianVoice.instance.option.name;
    report.onlineLeft = await EgyptianVoice.instance.leftToday();
    report.onlineError = EgyptianVoice.instance.lastError;
    try {
      final Object? engines = await _tts.getEngines;
      if (engines is List) {
        for (final Object? e in engines) {
          if (e is Map && e['name'] != null) {
            report.engines.add(e['name'].toString());
          }
        }
      }
    } catch (e) {
      report.enginesError = e.toString();
    }
    try {
      final Object? voices = await _tts.getVoices;
      if (voices is List) {
        for (final Object? v in voices) {
          if (v is! Map) continue;
          final String locale = (v['locale'] ?? '').toString();
          if (locale.toLowerCase().startsWith('ar')) {
            report.arabicVoices.add('${v['name'] ?? '?'} ($locale)');
          }
        }
      }
    } catch (e) {
      report.voicesError = e.toString();
    }
    try {
      report.arAvailable = await _tts.isLanguageAvailable('ar');
      report.arEgAvailable = await _tts.isLanguageAvailable('ar-EG');
    } catch (e) {
      report.availabilityError = e.toString();
    }
    // Speak first: this is the part that must never be silent. It goes through
    // the same path a reply takes, so it tests the voice that is really in use.
    try {
      await speak('أهلاً يا مصطفى، الصوت شغال.');
      report.spoke = true;
    } catch (e) {
      report.speakError = e.toString();
    }
    if (_bundled) {
      try {
        final String? direct = await BundledVoice.instance.render(
          'ده اختبار الصوت المدمج.',
        );
        report.bundledPath = direct;
        if (direct == null) {
          report.bundledError = BundledVoice.instance.error;
        }
      } catch (e) {
        report.bundledError = e.toString();
      }
    }
    // Then the file route the voice notes use.
    try {
      final String? path = await render(
        'ده اختبار التسجيل، لو سمعته يبقى الريكورد شغال.',
      );
      if (path == null) {
        report.renderError = 'المحرك رفض يكتب ملف تسجيل.';
      } else {
        report.renderPath = path;
      }
    } catch (e) {
      report.renderError = e.toString();
    }
    return report;
  }

  /// What the engine can actually do on this phone, for the settings row and
  /// for diagnosing a phone where the voice does not come out.
  Future<Map<String, Object>> diagnose() async {
    await init();
    final Map<String, Object> out = <String, Object>{
      'language': language,
      'ready': _ready,
    };
    try {
      final Object? langs = await _tts.getLanguages;
      if (langs is List) out['languages'] = langs.length;
    } catch (_) {}
    try {
      out['arAvailable'] = await _tts.isLanguageAvailable('ar');
    } catch (_) {}
    try {
      out['arEgAvailable'] = await _tts.isLanguageAvailable('ar-EG');
    } catch (_) {}
    return out;
  }

  /// Renders [text] to an audio file on the phone with the same voice and the
  /// same pace as speaking, so it can be sent as a voice note.
  ///
  /// Three attempts, because Android engines disagree about how a file is
  /// named: an absolute path, then a bare file name in the engine's own
  /// directory, then the engine's reported path. When every one fails the
  /// caller speaks the words out loud instead, so he still hears the voice.
  Future<String?> render(String text) async {
    final String clean = speakable(text);
    if (clean.isEmpty) return null;
    await init();
    if (online) {
      final String? path = await EgyptianVoice.instance.render(clean);
      if (path != null) return path;
    }
    if (_bundled) {
      final String? path = await BundledVoice.instance.render(clean);
      if (path != null) return path;
    }
    final Directory dir = await getApplicationDocumentsDirectory();
    final Directory notes = Directory('${dir.path}/voice')
      ..createSync(recursive: true);
    final String stamp = DateTime.now().millisecondsSinceEpoch.toString();

    final List<List<Object>> attempts = <List<Object>>[
      <Object>['${notes.path}/reply_$stamp.wav', true],
      <Object>['lumen_reply_$stamp.wav', false],
    ];
    for (final List<Object> attempt in attempts) {
      final String target = attempt[0] as String;
      final bool full = attempt[1] as bool;
      try {
        final Object? result = await _tts.synthesizeToFile(clean, target, full);
        final List<String> candidates = <String>[
          target,
          if (result is String && result.isNotEmpty) result,
          if (!full) '${dir.path}/$target',
          if (!full) '${dir.path}/voice/$target',
        ];
        for (final String candidate in candidates) {
          final File file = File(candidate);
          if (file.existsSync() && file.lengthSync() > 2048) {
            return file.path;
          }
        }
      } catch (_) {
        // Try the next shape of the call.
      }
    }
    return null;
  }

  /// True when the phone has any Arabic voice at all, which is what decides
  /// whether the spoken fallback is worth trying.
  Future<bool> hasArabic() async {
    await init();
    try {
      if (await _tts.isLanguageAvailable(language) == true) return true;
      if (await _tts.isLanguageAvailable('ar') == true) return true;
      if (await _tts.isLanguageAvailable('ar-EG') == true) return true;
    } catch (_) {}
    return false;
  }

  Future<void> stop() async {
    _speaking = false;
    speakingText.value = null;
    await EgyptianVoice.instance.stop();
    await BundledVoice.instance.stop();
    await _tts.stop();
  }

  /// What the engine should actually say: no markdown furniture, no code
  /// fences, no bare urls read out letter by letter.
  static String speakable(String text) {
    String out = text;
    out = out.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
    out = out.replaceAllMapped(
      RegExp(r'`([^`]*)`'),
      (Match m) => m.group(1) ?? '',
    );
    out = out.replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), ' ');
    out = out.replaceAllMapped(
      RegExp(r'\[([^\]]*)\]\([^)]*\)'),
      (Match m) => m.group(1) ?? '',
    );
    out = out.replaceAll(RegExp(r'https?://\S+'), ' ');
    out = out.replaceAll(RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true), '');
    out = out.replaceAll(RegExp(r'(\*\*|__|\*|_|~~)'), '');
    out = out.replaceAll(RegExp(r'^\s*[-•*]\s+', multiLine: true), '');
    out = out.replaceAll(RegExp(r'^\s*>\s?', multiLine: true), '');
    out = out.replaceAll(RegExp(r'[ \t]+'), ' ');
    out = out.replaceAll(RegExp(r'\n{3,}'), '\n\n');
    return out.trim();
  }
}

/// The result of [Voice.selfTest], one line per thing that could be wrong.
class VoiceReport {
  final List<String> engines = <String>[];
  final List<String> arabicVoices = <String>[];
  String chosen = 'ar';
  bool bundled = false;
  bool online = false;
  String onlineVoice = '';
  int onlineLeft = 0;
  String? onlineError;
  String engine = 'ar';
  String? bundledPath;
  String? bundledError;
  bool? arAvailable;
  bool? arEgAvailable;
  bool spoke = false;
  String? renderPath;
  String? enginesError;
  String? voicesError;
  String? availabilityError;
  String? speakError;
  String? renderError;

  bool get renderWorks => renderPath != null;
  bool get bundledWorks => bundled && bundledPath != null;
  bool get anyArabic =>
      arabicVoices.isNotEmpty || arAvailable == true || arEgAvailable == true;
}
