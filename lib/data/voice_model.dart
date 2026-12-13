import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/errors.dart';

/// Where the voice model is kept, how it arrives, and how it is removed.
///
/// The model is not in the APK: it is tens of megabytes, and the phone that
/// has to download it may be on a slow connection. It is fetched once from
/// settings, with real progress, checked against a known hash, unpacked on the
/// phone, and then used offline for good. Until it is there the app keeps
/// using the phone's own voice, and it never asks him to install anything.
class VoiceModel {
  VoiceModel._();

  static final VoiceModel instance = VoiceModel._();

  static const String _prefsKey = 'lumen.voice.model.ready';
  static const String _dirName = 'voice_model';

  /// The published archive: the low tier of the kareem voice, quantised, with
  /// its token table and the pronunciation data the engine reads from.
  static const String archiveUrl =
      'https://github.com/sasahussein01/lumen/releases/download/'
      'voice-kareem-low-int8/lumen-voice-kareem-low-int8.zip';

  /// Expected sha256 of the archive, lowercase hex. Empty skips the check.
  static const String archiveSha256 =
      '1d35c45ebcdd9549f38450043c0d88c45c503acdb527e44377c87ded1dd6fe91';

  /// Size of the archive, for the label before the server answers.
  static const int expectedBytes = 22536290;

  static const String modelName = 'ar_JO-kareem-low.onnx';
  static const String tokensName = 'tokens.txt';
  static const String dataDirName = 'espeak-ng-data';

  double _progress = 0;
  bool _downloading = false;
  bool _ready = false;
  String? _error;
  bool _loaded = false;

  double get progress => _progress;
  bool get downloading => _downloading;
  bool get ready => _ready;
  String? get error => _error;
  bool get configured => archiveUrl.isNotEmpty;

  Future<Directory> _dir() async {
    final Directory docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/$_dirName');
  }

  Future<File> modelFile() async => File('${(await _dir()).path}/$modelName');
  Future<File> tokensFile() async => File('${(await _dir()).path}/$tokensName');
  Future<Directory> dataDir() async =>
      Directory('${(await _dir()).path}/$dataDirName');

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final bool flag = prefs.getBool(_prefsKey) ?? false;
    if (!flag) return;
    _ready = await _installed();
  }

  /// True only when every piece the engine needs is on the phone.
  Future<bool> _installed() async {
    final File model = await modelFile();
    final File tokens = await tokensFile();
    final Directory data = await dataDir();
    return model.existsSync() &&
        model.lengthSync() > 1000000 &&
        tokens.existsSync() &&
        tokens.lengthSync() > 1000 &&
        data.existsSync();
  }

  Future<int> sizeOnDisk() async {
    final Directory dir = await _dir();
    if (!dir.existsSync()) return 0;
    int total = 0;
    try {
      await for (final FileSystemEntity e in dir.list(recursive: true)) {
        if (e is File) total += e.lengthSync();
      }
    } catch (_) {}
    return total;
  }

  /// Downloads and unpacks the model with progress. True when it is usable.
  Future<bool> download() async {
    if (!configured) {
      _error = 'مفيش صوت متاح للتحميل دلوقتي.';
      return false;
    }
    if (_downloading) return false;
    _downloading = true;
    _error = null;
    _progress = 0;
    try {
      final Directory dir = await _dir();
      dir.createSync(recursive: true);
      final File part = File('${dir.path}/voice.zip.part');
      if (part.existsSync()) part.deleteSync();
      await _fetch(archiveUrl, part, (int got, int total) {
        if (total > 0) _progress = got / total;
      });
      if (archiveSha256.isNotEmpty) {
        final String digest = sha256
            .convert(await part.readAsBytes())
            .toString();
        if (digest.toLowerCase() != archiveSha256.toLowerCase()) {
          part.deleteSync();
          _error = 'الملف اللي نزل مش مطابق. جرّب تاني.';
          _downloading = false;
          return false;
        }
      }
      final Archive archive = ZipDecoder().decodeBytes(
        await part.readAsBytes(),
      );
      extractArchiveToDiskSync(archive, dir.path);
      part.deleteSync();
      if (!await _installed()) {
        _error = 'الملف نزل بس مش كامل. جرّب تاني.';
        _downloading = false;
        return false;
      }
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, true);
      _progress = 1;
      _ready = true;
      _downloading = false;
      return true;
    } catch (e) {
      _downloading = false;
      _error = _short(e);
      return false;
    }
  }

  Future<void> delete() async {
    final Directory dir = await _dir();
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    }
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, false);
    _ready = false;
    _progress = 0;
  }

  static String _short(Object e) {
    // A download failure he can read: the exception itself is plumbing.
    if (e is! String) return friendlyError(e);
    final String raw = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
    return raw.length > 140 ? '${raw.substring(0, 140)}…' : raw;
  }

  Future<void> _fetch(
    String url,
    File dest,
    void Function(int got, int total)? onProgress,
  ) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 30);
    try {
      final HttpClientRequest req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      req.followRedirects = true;
      final HttpClientResponse res = await req.close();
      if (res.statusCode != 200) {
        throw HttpException('HTTP ${res.statusCode}');
      }
      final int total = res.contentLength;
      final IOSink sink = dest.openWrite();
      int got = 0;
      try {
        await for (final List<int> chunk in res) {
          sink.add(chunk);
          got += chunk.length;
          onProgress?.call(got, total);
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
    } finally {
      client.close();
    }
  }

  /// What the engine needs to start, or null when the model is not there.
  Future<Map<String, String>?> paths() async {
    await load();
    if (!_ready) return null;
    return <String, String>{
      'model': (await modelFile()).path,
      'tokens': (await tokensFile()).path,
      'data': (await dataDir()).path,
    };
  }

  /// A human size for the settings row.
  static String megabytes(int bytes) {
    if (bytes <= 0) return '';
    final double mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(0)} ميجا';
  }

  /// Only used by tests and by the settings sheet to show what is happening.
  String describe() {
    if (_downloading) return 'بيتحمل ${(_progress * 100).round()}%';
    if (_ready) return 'جاهز';
    if (_error != null) return 'فشل';
    if (!configured) return 'مش متاح';
    return 'مش متحمل';
  }

  /// Exposed for tests: a fake progress tick without touching the network.
  void debugSet({bool? ready, bool? downloading, double? progress}) {
    if (ready != null) _ready = ready;
    if (downloading != null) _downloading = downloading;
    if (progress != null) _progress = progress;
  }

  /// A small JSON blob the app can log when the download fails, so a failure is
  /// diagnosable from the phone without a cable.
  String diagnostics() => jsonEncode(<String, Object?>{
    'configured': configured,
    'ready': _ready,
    'downloading': _downloading,
    'progress': _progress,
    'error': _error,
    'url': archiveUrl,
  });
}
