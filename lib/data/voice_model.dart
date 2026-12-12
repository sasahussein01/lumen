import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the voice model is kept, how it arrives, and how it is removed.
///
/// The model is not in the APK: it is 60 MB or more, and the phone that has to
/// download it is on a slow connection. It is fetched once from settings, with
/// real progress, verified against a known hash, and then used offline for
/// good. Until it is there the app keeps using what it has, and it never asks
/// him to install anything on the phone itself.
class VoiceModel {
  VoiceModel._();

  static final VoiceModel instance = VoiceModel._();

  static const String _prefsKey = 'lumen.voice.model.ready';
  static const String _dirName = 'voice_model';

  /// Set when a model is chosen and published. Empty means there is nothing to
  /// download yet, and the settings row says so instead of failing later.
  static const String modelUrl = '';
  static const String tokensUrl = '';
  static const String configUrl = '';

  /// Expected sha256 of the model file, lowercase hex. Empty skips the check.
  static const String modelSha256 = '';

  /// Rough size for the progress label before the server answers.
  static const int expectedBytes = 0;

  double _progress = 0;
  bool _downloading = false;
  bool _ready = false;
  String? _error;
  bool _loaded = false;

  double get progress => _progress;
  bool get downloading => _downloading;
  bool get ready => _ready;
  String? get error => _error;
  bool get configured => modelUrl.isNotEmpty;

  Future<Directory> _dir() async {
    final Directory docs = await getApplicationDocumentsDirectory();
    return Directory('${docs.path}/$_dirName');
  }

  Future<File> modelFile() async => File('${(await _dir()).path}/model.onnx');
  Future<File> tokensFile() async => File('${(await _dir()).path}/tokens.txt');
  Future<File> configFile() async => File('${(await _dir()).path}/config.json');

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final bool flag = prefs.getBool(_prefsKey) ?? false;
    if (!flag) return;
    final File model = await modelFile();
    final File tokens = await tokensFile();
    _ready = model.existsSync() &&
        tokens.existsSync() &&
        model.lengthSync() > 1000000;
  }

  Future<int> sizeOnDisk() async {
    final File model = await modelFile();
    if (!model.existsSync()) return 0;
    return model.lengthSync();
  }

  /// Downloads the model with progress. Returns true when it is ready to use.
  Future<bool> download() async {
    if (!configured) {
      _error = 'مفيش موديل متاح للتحميل دلوقتي.';
      return false;
    }
    if (_downloading) return false;
    _downloading = true;
    _error = null;
    _progress = 0;
    try {
      final Directory dir = await _dir();
      dir.createSync(recursive: true);
      final File target = File('${dir.path}/model.onnx');
      final File part = File('${target.path}.part');
      await _fetch(modelUrl, part, (int got, int total) {
        if (total > 0) _progress = got / total;
      });
      if (modelSha256.isNotEmpty) {
        final String digest = sha256.convert(await part.readAsBytes()).toString();
        if (digest.toLowerCase() != modelSha256.toLowerCase()) {
          await part.delete();
          _error = 'الملف اللي نزل مش مطابق. جرّب تاني.';
          _downloading = false;
          return false;
        }
      }
      if (target.existsSync()) await target.delete();
      await part.rename(target.path);
      if (tokensUrl.isNotEmpty) {
        await _fetch(tokensUrl, await tokensFile(), null);
      }
      if (configUrl.isNotEmpty) {
        await _fetch(configUrl, await configFile(), null);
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

  /// The three files the runtime needs, or null when the model is not there.
  Future<Map<String, String>?> paths() async {
    await load();
    if (!_ready) return null;
    return <String, String>{
      'model': (await modelFile()).path,
      'tokens': (await tokensFile()).path,
      'config': (await configFile()).path,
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
    'url': modelUrl,
  });
}
