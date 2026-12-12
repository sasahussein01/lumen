import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../ai/ai_client.dart';
import '../core/app_settings.dart';
import '../data/models.dart';
import '../data/repository.dart';

class AppState extends ChangeNotifier {
  AppState(this.repo, {this.rootOverride});

  final Repository repo;
  final Directory? rootOverride;
  final HttpAiClient client = HttpAiClient();

  AppSettings settings = const AppSettings();
  List<ProviderConfig> providers = <ProviderConfig>[];
  final List<Conversation> conversations = <Conversation>[];
  String? activeId;
  bool loading = true;
  bool streaming = false;
  int workspaceVersion = 0;
  bool onboarded = false;

  Future<void> load() async {
    await repo.init(rootOverride: rootOverride);
    settings = await repo.loadSettings();
    onboarded = (await repo.prefs).getBool('onboarded') ?? false;
    providers = await repo.loadProviders();
    final List<Conversation> loaded = await repo.loadConversations();
    conversations
      ..clear()
      ..addAll(loaded);
    _sortConversations();
    loading = false;
    notifyListeners();
  }

  void _sortConversations() {
    conversations.sort((Conversation a, Conversation b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
  }

  ProviderConfig? providerById(String id) {
    for (final ProviderConfig p in providers) {
      if (p.id == id) return p;
    }
    return null;
  }

  ProviderConfig get activeProvider =>
      providerById(settings.providerId) ?? (providers.isNotEmpty ? providers.first : kFreeAiProvider);

  Conversation? get active {
    final String? id = activeId;
    if (id == null) return null;
    for (final Conversation c in conversations) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> completeOnboarding() async {
    onboarded = true;
    notifyListeners();
    await (await repo.prefs).setBool('onboarded', true);
  }

  Future<void> updateSettings(AppSettings next) async {
    settings = next;
    notifyListeners();
    await repo.saveSettings(next);
  }

  Future<void> saveProviders(List<ProviderConfig> next) async {
    providers = next;
    notifyListeners();
    await repo.saveProviders(next);
  }

  Future<void> upsertProvider(ProviderConfig provider) async {
    final List<ProviderConfig> next = List<ProviderConfig>.of(providers);
    final int index = next.indexWhere((ProviderConfig p) => p.id == provider.id);
    if (index >= 0) {
      next[index] = provider;
    } else {
      next.add(provider);
    }
    await saveProviders(next);
  }

  Future<void> removeProvider(String id) async {
    final List<ProviderConfig> next = providers.where((ProviderConfig p) => p.id != id).toList();
    await saveProviders(next);
    if (settings.providerId == id && next.isNotEmpty) {
      await updateSettings(settings.copyWith(providerId: next.first.id, model: next.first.model));
    }
  }

  Conversation createConversation({String? title, bool open = true}) {
    final ProviderConfig provider = activeProvider;
    final Conversation conv = Conversation(
      title: title ?? '',
      systemPrompt: settings.defaultSystemPrompt,
      providerId: provider.id,
      model: provider.model,
    );
    conversations.insert(0, conv);
    if (open) activeId = conv.id;
    notifyListeners();
    unawaited(repo.saveConversation(conv));
    return conv;
  }

  Future<void> deleteConversation(String id) async {
    conversations.removeWhere((Conversation c) => c.id == id);
    if (activeId == id) activeId = null;
    notifyListeners();
    await repo.deleteConversation(id);
  }

  Future<void> clearAllConversations() async {
    for (final Conversation c in List<Conversation>.of(conversations)) {
      await repo.deleteConversation(c.id);
    }
    conversations.clear();
    activeId = null;
    notifyListeners();
  }

  Future<void> saveConversation(Conversation conv) async {
    conv.updatedAt = DateTime.now();
    _sortConversations();
    notifyListeners();
    await repo.saveConversation(conv);
  }

  Future<void> togglePin(Conversation conv) async {
    conv.pinned = !conv.pinned;
    await saveConversation(conv);
  }

  void stopStreaming() {
    client.cancel();
  }

  Future<void> send(
    String text, {
    List<Attachment> attachments = const <Attachment>[],
  }) async {
    final Conversation? conv = active;
    if (conv == null) return;
    final String trimmed = text.trim();
    if (trimmed.isEmpty && attachments.isEmpty) return;

    final ChatMessage userMessage = ChatMessage(
      role: Role.user,
      text: trimmed,
      attachments: List<Attachment>.of(attachments),
    );
    conv.messages.add(userMessage);
    if (conv.title.isEmpty && settings.autoTitle) {
      final String source = trimmed.isEmpty ? (attachments.isEmpty ? '' : attachments.first.name) : trimmed;
      conv.title = source.length <= 42 ? source : '${source.substring(0, 42)}…';
    }
    final ProviderConfig provider = providerById(conv.providerId) ?? activeProvider;
    if (conv.model.isEmpty) conv.model = provider.model;
    conv.updatedAt = DateTime.now();
    _sortConversations();

    final ChatMessage reply = ChatMessage(role: Role.assistant, text: '', streaming: true);
    conv.messages.add(reply);
    streaming = true;
    notifyListeners();

    final List<AiMessage> wire = <AiMessage>[];
    final String systemPrompt = conv.systemPrompt.trim().isEmpty ? settings.defaultSystemPrompt.trim() : conv.systemPrompt.trim();
    if (systemPrompt.isNotEmpty) {
      wire.add(AiMessage(role: 'system', text: systemPrompt));
    }
    for (final ChatMessage m in conv.messages) {
      if (identical(m, reply)) continue;
      if (m.text.trim().isEmpty && m.attachments.isEmpty) continue;
      wire.add(AiMessage(
        role: m.role == Role.user ? 'user' : 'assistant',
        text: m.text,
        imagePaths: m.attachments.where((Attachment a) => a.isImage).map((Attachment a) => a.path).toList(),
      ));
    }

    try {
      final Stream<String> stream = client.stream(
        provider: provider,
        messages: wire,
        temperature: settings.temperature,
        maxTokens: settings.maxTokens,
      );
      await for (final String piece in stream) {
        reply.text += piece;
        notifyListeners();
      }
      if (reply.text.trim().isEmpty && reply.error == null) {
        reply.error = 'Empty response from ${provider.name}';
      }
    } catch (e) {
      reply.error = e.toString();
    } finally {
      reply.streaming = false;
      streaming = false;
      await repo.saveConversation(conv);
      notifyListeners();
    }
  }

  Future<void> retryLast(Conversation conv) async {
    if (conv.messages.isEmpty) return;
    final ChatMessage last = conv.messages.last;
    if (last.role != Role.assistant) return;
    conv.messages.remove(last);
    String text = '';
    List<Attachment> attachments = <Attachment>[];
    if (conv.messages.isNotEmpty && conv.messages.last.role == Role.user) {
      final ChatMessage user = conv.messages.removeLast();
      text = user.text;
      attachments = user.attachments;
    }
    notifyListeners();
    await send(text, attachments: attachments);
  }

  Future<void> clearChat(Conversation conv) async {
    conv.messages.clear();
    await saveConversation(conv);
  }

  Future<void> addWorkspaceText(String name, String content) async {
    await repo.writeWorkspaceFile(name, content);
    workspaceVersion++;
    notifyListeners();
  }

  void bumpWorkspace() {
    workspaceVersion++;
    notifyListeners();
  }

  Future<void> deleteWorkspaceFile(String path) async {
    await repo.deleteWorkspaceFile(path);
    workspaceVersion++;
    notifyListeners();
  }

  List<File> get workspaceFiles => repo.workspaceFiles();

  Future<String> importImage(File file) async {
    final String name = file.path.split(Platform.pathSeparator).last;
    return repo.importMedia(file, name);
  }
}
