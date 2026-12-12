import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_settings.dart';
import 'models.dart';

class Repository {
  late final Directory root;
  late final Directory chatsDir;
  late final Directory workspaceDir;
  late final Directory mediaDir;
  SharedPreferences? _prefs;

  Future<void> init({Directory? rootOverride}) async {
    final Directory base =
        rootOverride ?? await getApplicationDocumentsDirectory();
    root = rootOverride != null ? base : Directory('${base.path}/lumen');
    chatsDir = Directory('${root.path}/chats');
    workspaceDir = Directory('${root.path}/workspace');
    mediaDir = Directory('${root.path}/media');
    for (final Directory d in <Directory>[
      root,
      chatsDir,
      workspaceDir,
      mediaDir,
    ]) {
      if (!d.existsSync()) {
        await d.create(recursive: true);
      }
    }
    _prefs = await SharedPreferences.getInstance();
  }

  Future<SharedPreferences> get prefs async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<AppSettings> loadSettings() async {
    final SharedPreferences p = await prefs;
    final String? raw = p.getString('settings');
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final SharedPreferences p = await prefs;
    await p.setString('settings', jsonEncode(settings.toJson()));
  }

  /// Gemini first when the build carries a key, then the keyless endpoints.
  /// A provider with no key is left out instead of failing at send time.
  static List<ProviderConfig> _defaultProviders() => <ProviderConfig>[
    if (kGeminiProvider.apiKey.isNotEmpty) kGeminiProvider,
    kFlorateProvider,
    kFreeAiProvider,
  ];

  Future<List<ProviderConfig>> loadProviders() async {
    final SharedPreferences p = await prefs;
    final String? raw = p.getString('providers');
    if (raw == null) return _defaultProviders();
    try {
      final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
      final List<ProviderConfig> loaded = list
          .map(
            (dynamic e) => ProviderConfig.fromJson(e as Map<String, dynamic>),
          )
          .toList();
      if (loaded.isEmpty) return _defaultProviders();
      // A list saved before the key existed still gets the working provider,
      // so an update does not leave him on an endpoint that ran dry.
      if (kGeminiKey.isNotEmpty &&
          !loaded.any((ProviderConfig p) => p.id == 'gemini')) {
        loaded.insert(0, kGeminiProvider);
      }
      return loaded;
    } catch (_) {
      return _defaultProviders();
    }
  }

  Future<void> saveProviders(List<ProviderConfig> providers) async {
    final SharedPreferences p = await prefs;
    await p.setString(
      'providers',
      jsonEncode(providers.map((ProviderConfig e) => e.toJson()).toList()),
    );
  }

  Future<List<Conversation>> loadConversations() async {
    final List<Conversation> out = <Conversation>[];
    if (!chatsDir.existsSync()) return out;
    for (final FileSystemEntity entity in chatsDir.listSync()) {
      if (entity is! File || !entity.path.endsWith('.json')) continue;
      try {
        final Map<String, dynamic> json =
            jsonDecode(await entity.readAsString()) as Map<String, dynamic>;
        out.add(Conversation.fromJson(json));
      } catch (_) {
        // Skip a corrupt chat file rather than losing the rest.
      }
    }
    out.sort(
      (Conversation a, Conversation b) => b.updatedAt.compareTo(a.updatedAt),
    );
    return out;
  }

  Future<void> saveConversation(Conversation conversation) async {
    final File file = File('${chatsDir.path}/${conversation.id}.json');
    final String data = jsonEncode(conversation.toJson());
    final File tmp = File('${file.path}.tmp');
    await tmp.writeAsString(data, flush: true);
    await tmp.rename(file.path);
  }

  Future<void> deleteConversation(String id) async {
    final File file = File('${chatsDir.path}/$id.json');
    if (file.existsSync()) await file.delete();
  }

  Future<String> importMedia(File source, String name) async {
    final String safe = name.replaceAll(RegExp(r'[^\w\.\-]'), '_');
    final File target = File('${mediaDir.path}/${newId()}_$safe');
    await source.copy(target.path);
    return target.path;
  }

  Future<File> writeWorkspaceFile(String name, String content) async {
    final File file = File('${workspaceDir.path}/$name');
    await file.writeAsString(content, flush: true);
    return file;
  }

  Future<File> importWorkspaceFile(File source, String name) async {
    final File file = File('${workspaceDir.path}/$name');
    await source.copy(file.path);
    return file;
  }

  List<File> workspaceFiles() {
    if (!workspaceDir.existsSync()) return <File>[];
    final List<File> files = workspaceDir
        .listSync()
        .whereType<File>()
        .where((File f) => !f.path.endsWith('.tmp'))
        .toList();
    files.sort(
      (File a, File b) =>
          b.statSync().modified.compareTo(a.statSync().modified),
    );
    return files;
  }

  /// Renames a workspace file in place, keeping it in the workspace folder and
  /// its position in the list. Returns the new path.
  Future<String> renameWorkspaceFile(String path, String newName) async {
    final File source = File(path);
    final String clean = newName
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
        .trim();
    if (clean.isEmpty) return path;
    final String dir = source.parent.path;
    final File target = File('$dir/$clean');
    if (target.path == source.path) return path;
    final File moved = await source.rename(target.path);
    return moved.path;
  }

  Future<void> deleteWorkspaceFile(String path) async {
    final File f = File(path);
    if (f.existsSync()) await f.delete();
  }

  Future<int> storageBytes() async {
    int total = 0;
    if (!root.existsSync()) return 0;
    for (final FileSystemEntity e in root.listSync(recursive: true)) {
      if (e is File) {
        try {
          total += e.lengthSync();
        } catch (_) {}
      }
    }
    return total;
  }
}

/// A test hook for the provider order.
class RepositoryTestHook {
  static List<ProviderConfig> defaultProviders() =>
      Repository._defaultProviders();
}
