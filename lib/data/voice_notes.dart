import 'dart:async';
import 'dart:io';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// Recording and playing voice notes. Both sides are the device's own: the
/// microphone through the platform recorder, playback through the platform
/// player. No network, no key, no limit on length beyond the file itself.
class VoiceNotes {
  VoiceNotes._();

  static final VoiceNotes instance = VoiceNotes._();

  // Created on first use, not at construction: the platform recorder is a
  // plugin, and building it on a platform without one (a test, a preview)
  // should not throw.
  AudioRecorder? _recorderLazy;
  AudioRecorder get _recorder => _recorderLazy ??= AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  bool _recording = false;
  DateTime? _started;
  String? _path;
  String? _playing;

  bool get recording => _recording;

  /// Path of the note currently being played, if any.
  String? get playing => _playing;

  Stream<PlayerState> get playerState => _player.playerStateStream;

  Duration get elapsed {
    final DateTime? start = _started;
    if (start == null) return Duration.zero;
    return DateTime.now().difference(start);
  }

  Future<bool> hasPermission() async {
    try {
      return await _recorder.hasPermission();
    } catch (_) {
      return false;
    }
  }

  /// Starts a recording into a new file in the app's own folder. Returns false
  /// when the microphone is not allowed, so the UI can say so instead of
  /// pretending to record.
  Future<bool> start() async {
    if (_recording) return true;
    if (!await hasPermission()) return false;
    final Directory dir = await getApplicationDocumentsDirectory();
    final Directory notes = Directory('${dir.path}/voice')
      ..createSync(recursive: true);
    final String stamp = DateTime.now().millisecondsSinceEpoch.toString();
    final String path = '${notes.path}/note_$stamp.m4a';
    try {
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000),
        path: path,
      );
    } catch (_) {
      return false;
    }
    _recording = true;
    _started = DateTime.now();
    _path = path;
    return true;
  }

  /// Stops and returns the finished file, or null when nothing usable was
  /// recorded (a tap that lasted no time at all).
  Future<String?> stop() async {
    if (!_recording) return null;
    _recording = false;
    final Duration length = elapsed;
    _started = null;
    String? path;
    try {
      path = await _recorder.stop();
    } catch (_) {
      path = _path;
    }
    _path = null;
    if (path == null) return null;
    final File file = File(path);
    if (!file.existsSync() || file.lengthSync() < 1200) {
      try {
        file.deleteSync();
      } catch (_) {}
      return null;
    }
    // Anything under a second is a mis-tap, not a note.
    if (length.inMilliseconds < 700) {
      try {
        file.deleteSync();
      } catch (_) {}
      return null;
    }
    return path;
  }

  Future<void> cancel() async {
    if (!_recording) return;
    _recording = false;
    _started = null;
    final String? path = _path;
    _path = null;
    try {
      await _recorder.cancel();
    } catch (_) {}
    if (path != null) {
      try {
        File(path).deleteSync();
      } catch (_) {}
    }
  }

  Future<void> play(String path) async {
    if (_playing == path) {
      await stopPlayback();
      return;
    }
    try {
      await _player.stop();
      await _player.setFilePath(path);
      _playing = path;
      await _player.play();
      _player.playerStateStream.listen((PlayerState state) {
        if (state.processingState == ProcessingState.completed) {
          _playing = null;
        }
      });
    } catch (_) {
      _playing = null;
    }
  }

  Future<void> stopPlayback() async {
    _playing = null;
    try {
      await _player.stop();
    } catch (_) {}
  }

  /// A voice note is recognised by its extension: the recorder writes m4a,
  /// and anything he forwards in may be mp3, wav, ogg or aac.
  static bool isNote(String name) {
    final String n = name.toLowerCase();
    return n.endsWith('.m4a') ||
        n.endsWith('.mp3') ||
        n.endsWith('.wav') ||
        n.endsWith('.ogg') ||
        n.endsWith('.aac') ||
        n.endsWith('.opus');
  }

  /// "٠:٠٧" style length, used on the chip and in the recorder.
  static String clock(Duration d) {
    final int minutes = d.inMinutes;
    final int seconds = d.inSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}
