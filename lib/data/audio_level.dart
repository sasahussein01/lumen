import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// How loud the audio Lumen is speaking right now, read from the file it is
/// actually playing.
///
/// The voice screens move with this rather than with a timer: a pulse that
/// runs on its own is a decoration, and a decoration that implies "I am
/// listening" when the microphone is shut is a lie. When the phone's own speech
/// engine is the one talking there is no file to measure, so [live] is false and
/// the screen shows a still ring instead of pretending.
class AudioLevel {
  AudioLevel._();

  /// 0 to 1, the loudness of the sentence being spoken.
  static final ValueNotifier<double> value = ValueNotifier<double>(0);

  /// True while [value] comes from real audio rather than from silence.
  static final ValueNotifier<bool> live = ValueNotifier<bool>(false);

  static const int frameMs = 40;

  static Timer? _timer;
  static List<double>? _frames;
  static String? _path;

  /// Follows [player], which is playing [path]. Cheap after the first time for
  /// the same file: the envelope is cached in memory.
  static Future<void> track(AudioPlayer player, String path) async {
    _stopTimer();
    if (_path != path || _frames == null) {
      _frames = await _envelope(path);
      _path = path;
    }
    final List<double> frames = _frames ?? const <double>[];
    if (frames.isEmpty) {
      stop();
      return;
    }
    live.value = true;
    _timer = Timer.periodic(const Duration(milliseconds: 60), (Timer _) {
      final int index = player.position.inMilliseconds ~/ frameMs;
      value.value = index >= 0 && index < frames.length ? frames[index] : 0;
    });
  }

  static void stop() {
    _stopTimer();
    value.value = 0;
    live.value = false;
  }

  static void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  /// The loudness of a wav file, one number per [frameMs].
  static Future<List<double>> _envelope(String path) async {
    try {
      final Uint8List bytes = await File(path).readAsBytes();
      return envelopeOf(bytes);
    } catch (_) {
      return const <double>[];
    }
  }

  /// Reads a RIFF wav: 16-bit PCM or 8-bit mu-law, mono or stereo, and returns
  /// the loudness of each frame scaled so the loudest frame is 1.
  static List<double> envelopeOf(Uint8List bytes) {
    if (bytes.length < 44) return const <double>[];
    final ByteData data = ByteData.view(bytes.buffer, bytes.offsetInBytes);
    int format = data.getUint16(20, Endian.little);
    int channels = data.getUint16(22, Endian.little);
    int rate = data.getUint32(24, Endian.little);
    int bits = data.getUint16(34, Endian.little);
    if (channels < 1) channels = 1;
    if (rate <= 0) rate = 22050;

    // The data chunk is not always at a fixed offset, so it is searched for.
    int at = 12;
    int dataStart = -1;
    int dataLength = 0;
    while (at + 8 <= bytes.length) {
      final String id = String.fromCharCodes(bytes, at, at + 4);
      final int size = data.getUint32(at + 4, Endian.little);
      if (id == 'data') {
        dataStart = at + 8;
        dataLength = size;
        break;
      }
      at += 8 + size + (size.isOdd ? 1 : 0);
    }
    if (dataStart < 0) return const <double>[];
    if (dataStart + dataLength > bytes.length) {
      dataLength = bytes.length - dataStart;
    }
    final int frameSamples = (rate * frameMs / 1000).round() * channels;
    final int bytesPerSample = bits == 8 ? 1 : 2;
    final int frameBytes = frameSamples * bytesPerSample;
    if (frameBytes <= 0) return const <double>[];

    final List<double> out = <double>[];
    for (int start = 0; start + frameBytes <= dataLength; start += frameBytes) {
      double sum = 0;
      int count = 0;
      for (int i = 0; i < frameSamples; i++) {
        final int o = dataStart + start + i * bytesPerSample;
        if (o >= bytes.length) break;
        double s;
        if (format == 7 || bits == 8) {
          s = _muLaw(bytes[o]) / 32768.0;
        } else {
          s = data.getInt16(o, Endian.little) / 32768.0;
        }
        sum += s * s;
        count++;
      }
      out.add(count == 0 ? 0 : sqrt(sum / count));
    }
    final double peak = out.fold<double>(0, (double a, double b) => max(a, b));
    if (peak <= 0) return out;
    return out.map((double v) => (v / peak).clamp(0.0, 1.0)).toList();
  }

  /// G.711 mu-law, which is what the online Egyptian voice comes back in.
  static double _muLaw(int byte) {
    int u = (~byte) & 0xFF;
    final int sign = u & 0x80;
    final int exponent = (u >> 4) & 0x07;
    final int mantissa = u & 0x0F;
    int sample = ((mantissa << 3) + 0x84) << exponent;
    sample -= 0x84;
    return sign != 0 ? -sample.toDouble() : sample.toDouble();
  }
}
