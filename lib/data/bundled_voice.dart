import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'voice_model.dart';
import '../core/errors.dart';
import 'audio_level.dart';

/// The voice that runs on the phone itself: the model he approved, spoken by a
/// small engine that runs inside the app. No key, no network, no device voice.
///
/// It stays silent about its own problems: when the model is missing or the
/// engine refuses to start, [ensure] returns false and the caller falls back to
/// the phone voice, so nothing in the app ever goes quiet.
class BundledVoice {
  BundledVoice._();

  static final BundledVoice instance = BundledVoice._();

  final AudioPlayer _player = AudioPlayer();

  sherpa.OfflineTts? _tts;
  bool _tried = false;
  String? _error;
  String? _lastPath;

  bool get ready => _tts != null;
  String? get error => _error;
  bool get speaking => _player.playing;

  /// Forgets a previous attempt so a fresh download is picked up.
  void reset() {
    _tried = false;
    _tts = null;
    _error = null;
  }

  /// Starts the engine once, from whatever is on disk. False means "use the
  /// phone voice instead".
  Future<bool> ensure() async {
    if (_tts != null) return true;
    if (_tried) return false;
    _tried = true;
    try {
      final Map<String, String>? paths = await VoiceModel.instance.paths();
      if (paths == null) {
        _error = 'الصوت مش متحمّل.';
        return false;
      }
      sherpa.initBindings();
      _tts = sherpa.OfflineTts(
        sherpa.OfflineTtsConfig(
          model: sherpa.OfflineTtsModelConfig(
            vits: sherpa.OfflineTtsVitsModelConfig(
              model: paths['model']!,
              tokens: paths['tokens']!,
              dataDir: paths['data']!,
              // The pace he approved: the model's own default, untouched.
              lengthScale: 1.0,
            ),
            numThreads: 2,
          ),
          maxNumSentences: 1,
        ),
      );
      return true;
    } catch (e) {
      _error = _short(e);
      _tts = null;
      return false;
    }
  }

  /// Speaks [text] out loud. False means the engine could not produce audio,
  /// and the caller should speak it another way.
  Future<bool> speak(String text) async {
    final String? path = await render(text);
    if (path == null) return false;
    try {
      await _player.stop();
      await _player.setFilePath(path);
      // The screen follows this, so the pulse is the sound itself.
      unawaited(AudioLevel.track(_player, path));
      unawaited(_player.play());
      return true;
    } catch (e) {
      _error = _short(e);
      return false;
    }
  }

  /// Renders [text] to a wav file on the phone, for voice notes and for the
  /// self test. Null means the engine could not do it.
  Future<String?> render(String text) async {
    if (!await ensure()) return null;
    final sherpa.OfflineTts? tts = _tts;
    if (tts == null) return null;
    try {
      final sherpa.GeneratedAudio audio = tts.generate(
        text: text,
        sid: 0,
        speed: 1.0,
      );
      if (audio.samples.isEmpty) {
        _error = 'المحرك رجّع صوت فاضي.';
        return null;
      }
      final Directory docs = await getApplicationDocumentsDirectory();
      final Directory notes = Directory('${docs.path}/voice')
        ..createSync(recursive: true);
      final String stamp = DateTime.now().millisecondsSinceEpoch.toString();
      final File out = File('${notes.path}/lumen_$stamp.wav');
      out.writeAsBytesSync(_wav(audio.samples, audio.sampleRate));
      _lastPath = out.path;
      return out.path;
    } catch (e) {
      _error = _short(e);
      return null;
    }
  }

  /// The last file it wrote, for the settings test to play back.
  String? get lastPath => _lastPath;

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
  }

  /// Exposed for tests: the exact bytes handed to the player.
  static Uint8List debugWav(Float32List samples, int sampleRate) =>
      _wav(samples, sampleRate);

  /// 16-bit mono PCM with a wav header, which every Android player takes.
  static Uint8List _wav(Float32List samples, int sampleRate) {
    final int n = samples.length;
    final ByteData header = ByteData(44);
    final int dataBytes = n * 2;
    void ascii(int at, String s) {
      for (int i = 0; i < s.length; i++) {
        header.setUint8(at + i, s.codeUnitAt(i));
      }
    }

    ascii(0, 'RIFF');
    header.setUint32(4, 36 + dataBytes, Endian.little);
    ascii(8, 'WAVE');
    ascii(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    ascii(36, 'data');
    header.setUint32(40, dataBytes, Endian.little);

    final Uint8List out = Uint8List(44 + dataBytes);
    out.setRange(0, 44, header.buffer.asUint8List());
    final ByteData body = ByteData.view(out.buffer, 44, dataBytes);
    for (int i = 0; i < n; i++) {
      final double v = samples[i].clamp(-1.0, 1.0).toDouble();
      body.setInt16(i * 2, (v * 32767).round(), Endian.little);
    }
    return out;
  }

  static String _short(Object e) {
    // A download failure he can read: the exception itself is plumbing.
    if (e is! String) return friendlyError(e);
    final String raw = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    return raw.length > 160 ? '${raw.substring(0, 160)}…' : raw;
  }

  /// Exposed for tests only: how loud the rendered audio is, which is the one
  /// thing that can be checked without an ear.
  static double peakOf(Float32List samples) {
    double peak = 0;
    for (final double s in samples) {
      peak = math.max(peak, s.abs());
    }
    return peak;
  }
}
