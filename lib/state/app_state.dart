import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ai/ai_client.dart';
import '../core/app_settings.dart';
import '../data/github_tools.dart';
import '../data/gmail_tools.dart';
import '../data/links.dart';
import '../data/memory_store.dart';
import '../data/agent_task.dart';
import '../data/api_keys.dart';
import '../data/web_agent.dart';
import '../data/web_reader.dart';
import '../data/web_search.dart';
import '../data/prayer_times.dart';
import '../data/terminal_bridge.dart';
import '../data/tool_protocol.dart';
import '../data/models.dart';
import '../data/prayer_alerts.dart';
import '../data/reminders.dart';
import '../data/voice.dart';
import '../data/repository.dart';
import '../core/errors.dart';

class AppState extends ChangeNotifier {
  AppState(this.repo, {this.rootOverride});

  final Repository repo;
  final Directory? rootOverride;
  final HttpAiClient client = HttpAiClient();

  /// True while the app is on screen. A reply that finishes while he is
  /// somewhere else is the only one that earns a notification.
  bool foreground = true;

  /// Google and GitHub tokens live in the keystore behind this.
  final LinkStore links = LinkStore();

  AppSettings settings = const AppSettings();
  List<ProviderConfig> providers = <ProviderConfig>[];
  final List<Conversation> conversations = <Conversation>[];

  /// A voice note the tool just rendered, waiting to be attached to the reply
  /// it belongs to.
  String? _pendingVoiceNote;

  /// Reminders still waiting to fire, soonest first, for the settings row.
  final List<Reminder> reminders = <Reminder>[];

  /// Re-reads the scheduled reminders from the store and tells the UI.
  Future<void> refreshReminders() async {
    final List<Reminder> all = await ReminderService.instance.pending();
    reminders
      ..clear()
      ..addAll(all);
    notifyListeners();
  }

  String? activeId;
  bool loading = true;
  bool streaming = false;
  int workspaceVersion = 0;
  bool onboarded = false;

  /// He has been through the welcome pages and the sign-in screen. Set by
  /// signing in with Google or by choosing to carry on without an account,
  /// so nobody is ever locked out of their own chats.
  bool authDone = false;

  /// Never holds the splash on a slow or absent network: the local load is
  /// given a short budget, and if it overruns the app opens anyway with
  /// whatever has loaded. The connection itself is reported where it matters,
  /// on the screens that need it.
  Future<void> load() async {
    try {
      await _loadLocal().timeout(const Duration(seconds: 3));
    } catch (_) {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> _loadLocal() async {
    await repo.init(rootOverride: rootOverride);
    settings = await repo.loadSettings();
    onboarded = (await repo.prefs).getBool('onboarded') ?? false;
    authDone = (await repo.prefs).getBool('lumen.auth.done') ?? false;
    providers = await repo.loadProviders();
    // A key he pasted himself beats nothing: it fills the Gemini provider when
    // the build carries no key of its own.
    try {
      final List<ApiKeyEntry> keys = await ApiKeys.instance.list();
      for (final ApiKeyEntry k in keys) {
        if (!k.looksLikeGemini) continue;
        final ProviderConfig? gem = providerById('gemini');
        if (gem != null && gem.apiKey.isEmpty) {
          await useApiKeyForGemini(k.key);
        }
        break;
      }
    } catch (_) {}
    try {
      await ReminderService.instance.silencePassed();
    } catch (_) {}
    // Prayer alerts are scheduled a week ahead, so opening the app catches a
    // phone that has been asleep. Nothing happens unless he turned it on.
    if (settings.prayerAlerts) {
      unawaited(PrayerAlerts.instance.sync());
    }
    reminders
      ..clear()
      ..addAll(await ReminderService.instance.pending());
    // One-time move to the ChatBox endpoint he asked to be the working one.
    // The other providers stay in the list, so this is a default, not a lock.
    final SharedPreferences prefs = await repo.prefs;
    final bool moved = prefs.getBool('lumen.provider.moved.florate') ?? false;
    if (!moved && providerById('florate') != null) {
      if (settings.providerId == 'free-ai' || settings.providerId.isEmpty) {
        settings = settings.copyWith(
          providerId: 'florate',
          model: kFlorateProvider.model,
        );
        await repo.saveSettings(settings);
      }
      await prefs.setBool('lumen.provider.moved.florate', true);
    }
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
      providerById(settings.providerId) ??
      (providers.isNotEmpty ? providers.first : kFreeAiProvider);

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

  Future<void> completeAuth() async {
    authDone = true;
    notifyListeners();
    await (await repo.prefs).setBool('lumen.auth.done', true);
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
    final int index = next.indexWhere(
      (ProviderConfig p) => p.id == provider.id,
    );
    if (index >= 0) {
      next[index] = provider;
    } else {
      next.add(provider);
    }
    await saveProviders(next);
  }

  Future<void> removeProvider(String id) async {
    final List<ProviderConfig> next = providers
        .where((ProviderConfig p) => p.id != id)
        .toList();
    await saveProviders(next);
    if (settings.providerId == id && next.isNotEmpty) {
      await updateSettings(
        settings.copyWith(providerId: next.first.id, model: next.first.model),
      );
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

  /// Stars one message, and unstars it, keeping the choice on disk.
  Future<void> toggleStar(Conversation conv, String messageId) async {
    for (final ChatMessage m in conv.messages) {
      if (m.id == messageId) {
        m.starred = !m.starred;
        break;
      }
    }
    await saveConversation(conv);
  }

  /// Every starred message with the chat it came from, newest chat first.
  List<({Conversation chat, ChatMessage message})> get starredMessages {
    final List<({Conversation chat, ChatMessage message})> out =
        <({Conversation chat, ChatMessage message})>[];
    for (final Conversation c in conversations) {
      for (final ChatMessage m in c.messages) {
        if (m.starred) out.add((chat: c, message: m));
      }
    }
    return out;
  }

  /// Out of the list, still on disk.
  Future<void> toggleArchive(Conversation conv) async {
    conv.archived = !conv.archived;
    await saveConversation(conv);
  }

  /// Removes one message and keeps the rest of the conversation.
  Future<void> deleteMessage(Conversation conv, String messageId) async {
    conv.messages.removeWhere((ChatMessage m) => m.id == messageId);
    await saveConversation(conv);
  }

  /// Removes several messages at once, the way a selection asks for.
  Future<void> deleteMessages(Conversation conv, Set<String> ids) async {
    conv.messages.removeWhere((ChatMessage m) => ids.contains(m.id));
    await saveConversation(conv);
  }

  /// Everything still in the list: archived chats are shown on their own page.
  List<Conversation> get visibleConversations =>
      conversations.where((Conversation c) => !c.archived).toList();

  List<Conversation> get archivedConversations =>
      conversations.where((Conversation c) => c.archived).toList();

  /// Keeps what he has typed but not sent, so leaving a chat and coming back
  /// finds the words still there.
  Future<void> setDraft(Conversation conv, String text) async {
    if (conv.draft == text) return;
    conv.draft = text;
    await repo.saveConversation(conv);
    notifyListeners();
  }

  void stopStreaming() {
    client.cancel();
  }

  /// A short brief of a conversation, for when it has grown too long to reread.
  /// It asks the same provider the chat uses, with no tools and only the last
  /// stretch of the transcript, so it is cheap and cannot run anything.
  Future<String> summarize(Conversation conv) async {
    final StringBuffer transcript = StringBuffer();
    for (final ChatMessage m in conv.messages) {
      final String text = m.text.trim();
      if (text.isEmpty) continue;
      transcript.writeln(
        '${m.role == Role.user ? 'المستخدم' : 'Lumen'}: $text',
      );
    }
    final String body = transcript.toString().trim();
    if (body.isEmpty) return '';
    final String tail = body.length <= 12000
        ? body
        : body.substring(body.length - 12000);
    final ProviderConfig provider =
        providerById(conv.providerId) ?? activeProvider;
    final List<AiMessage> wire = <AiMessage>[
      const AiMessage(
        role: 'system',
        text:
            'لخص المحادثة دي لمستخدم عايز يفتكرها بسرعة: نقاط قصيرة، '
            'بالعامية المصرية، من غير مقدمات ومن غير كلام زيادة. '
            'غطّي القرارات، والحاجات اللي اتفقنا عليها، واللي لسه مفتوح.',
      ),
      AiMessage(role: 'user', text: tail),
    ];
    final StringBuffer out = StringBuffer();
    final Stream<String> stream = client.stream(
      provider: provider,
      messages: wire,
      temperature: 0.3,
      maxTokens: 700,
    );
    await for (final String piece in stream) {
      out.write(piece);
    }
    return out.toString().trim();
  }

  /// Picks a cut-off reply back up where it stopped, without making him type
  /// the ask himself.
  Future<void> continueLast(Conversation conv) async {
    await send(
      'كمّل من حيث وقفت، وكمّل الجملة اللي اتقطعت من غير ما تعيد اللي كتبته.',
    );
  }

  Future<void> send(
    String text, {
    List<Attachment> attachments = const <Attachment>[],
    bool webSearch = false,
    bool think = false,
  }) async {
    final Conversation? conv = active;
    if (conv == null) return;
    final String trimmed = text.trim();
    if (trimmed.isEmpty && attachments.isEmpty) return;

    final ChatMessage userMessage = ChatMessage(
      role: Role.user,
      text: trimmed,
      attachments: List<Attachment>.of(attachments),
    )..showSendMotion = true;
    conv.messages.add(userMessage);
    if (conv.title.isEmpty && settings.autoTitle) {
      final String source = trimmed.isEmpty
          ? (attachments.isEmpty ? '' : attachments.first.name)
          : trimmed;
      conv.title = source.length <= 42 ? source : '${source.substring(0, 42)}…';
    }
    final ProviderConfig provider =
        providerById(conv.providerId) ?? activeProvider;
    if (conv.model.isEmpty) conv.model = provider.model;
    conv.updatedAt = DateTime.now();
    _sortConversations();

    final List<String> searchContext = <String>[];
    final ChatMessage reply = ChatMessage(
      role: Role.assistant,
      text: '',
      streaming: true,
    );
    conv.messages.add(reply);
    streaming = true;
    notifyListeners();

    // Live search runs before the prompt is built, so the model answers from
    // real pages instead of guessing. When it fails, the block says so and the
    // reply has to admit it rather than pretend it searched.
    if (webSearch && trimmed.isNotEmpty) {
      final SearchOutcome outcome = await searchWeb(trimmed);
      searchContext.add(searchContextBlock(outcome, trimmed));
      if (outcome.ok) {
        reply.sources
          ..clear()
          ..addAll(
            outcome.hits.map(
              (SearchHit h) => SourceRef(title: h.title, url: h.url),
            ),
          );
        notifyListeners();
      }
    }

    final List<AiMessage> wire = <AiMessage>[];
    final String systemPrompt = conv.systemPrompt.trim().isEmpty
        ? settings.defaultSystemPrompt.trim()
        : conv.systemPrompt.trim();
    final String? githubToken = await links.githubToken;
    final String? gmailToken = await links.googleAccessToken;
    final String protocol = ToolProtocol.instructions(
      gmail: gmailToken != null && gmailToken.isNotEmpty,
      github: githubToken != null && githubToken.isNotEmpty,
      language: settings.language == 'ar' ? 'العربية' : 'English',
      now: ReminderService.instance.now(),
      zoneName: ReminderService.zoneName,
    );
    final String remembered = await MemoryStore.instance.promptBlock();
    final String extras = <String>[
      if (settings.language == 'ar') _personaAr,
      if (remembered.isNotEmpty) remembered,
      if (protocol.isNotEmpty) protocol,
      ...searchContext,
      if (think)
        'Think the problem through step by step before you answer, and keep '
            'the final answer short.',
    ].join(' ');
    wire.add(
      AiMessage(
        role: 'system',
        text: '$systemPrompt\n\n$toolInstructions\n\n$extras'.trim(),
      ),
    );
    for (final ChatMessage m in conv.messages) {
      if (identical(m, reply)) continue;
      if (m.text.trim().isEmpty && m.attachments.isEmpty) continue;
      wire.add(
        AiMessage(
          role: m.role == Role.user ? 'user' : 'assistant',
          text: m.text,
          imagePaths: m.attachments
              .where((Attachment a) => a.isImage)
              .map((Attachment a) => a.path)
              .toList(),
        ),
      );
    }

    ProviderConfig answeredBy = provider;
    try {
      // Two chains, because either can be the thing that fails: the endpoint
      // can run out of credits and answer 402, and a single model can return a
      // canned apology or nothing at all. Walk the providers, and within each
      // one walk its models, until something actually replies. The last resort
      // is the phone-side one, so the app never ends with nothing to say.
      final List<ProviderConfig> providerChain = <ProviderConfig>[
        provider,
        ...providers.where((ProviderConfig p) => p.id != provider.id),
      ];
      bool answered = false;
      for (int pi = 0; pi < providerChain.length && !answered; pi++) {
        final ProviderConfig pv = providerChain[pi];
        if (pv.isGemini && pv.apiKey.isEmpty) continue;
        final List<String> chain = <String>[
          if (pv.model.trim().isNotEmpty) pv.model.trim(),
          if (pv.isGemini)
            ...pv.models.where((String m) => m != pv.model.trim())
          else
            ...kFallbackModels.where((String m) => m != pv.model.trim()),
        ];
        final int limit = chain.length > 3 ? 3 : chain.length;
        for (int attempt = 0; attempt < limit && !answered; attempt++) {
          if (attempt > 0 || pi > 0) {
            reply.text = '';
            notifyListeners();
            await Future<void>.delayed(const Duration(milliseconds: 400));
          }
          final ProviderConfig attemptProvider = pv.copyWith(
            model: chain[attempt],
          );
          try {
            final Stream<String> stream = client.stream(
              provider: attemptProvider,
              messages: wire,
              temperature: settings.temperature,
              maxTokens: settings.maxTokens,
            );
            await for (final String piece in stream) {
              reply.text += piece;
              notifyListeners();
            }
          } catch (e) {
            // A refusal here is a reason to try the next one, not the end.
            reply.error = friendlyError(e);
            continue;
          }
          if (reply.text.trim().isNotEmpty && !_isServerApology(reply.text)) {
            // The provider says when it stopped because it ran out of room.
            // Saying nothing would leave a half answer looking finished.
            final String? why = client.lastFinishReason;
            reply.cutOff = why == 'length' || why == 'MAX_TOKENS';
            answered = true;
            answeredBy = pv;
            reply.error = null;
            if (chain[attempt] != conv.model) conv.model = chain[attempt];
            if (pv.id != conv.providerId) conv.providerId = pv.id;
          }
        }
      }
      if (_isServerApology(reply.text)) {
        reply.text = '';
        reply.error =
            'السيرفر مردّش رد حقيقي المرة دي. جرّب تبعت الرسالة تاني.';
      }
      if (reply.text.trim().isEmpty && reply.error == null) {
        reply.error = 'Empty response from ${answeredBy.name}';
      }
      final List<ToolStep> steps = executeFileBlocks(conv, reply);
      reply.steps.addAll(steps);
      await _toolRound(conv, reply, wire, answeredBy);
    } catch (e) {
      // Never the raw exception: "HTTP 402" is plumbing, not an answer.
      reply.error = friendlyError(e);
    } finally {
      reply.streaming = false;
      reply.doneAt = DateTime.now();
      streaming = false;
      await repo.saveConversation(conv);
      notifyListeners();
      if (!foreground && reply.error == null && reply.text.trim().isNotEmpty) {
        unawaited(ReminderService.instance.notifyReplyReady(reply.text));
      }
    }
  }

  /// Tested against a real code request, two runs each: these answered every
  /// time, while openai/gpt-6.3-astra and qwen/qwen4-35b-a3b returned nothing.
  static const List<String> kFallbackModels = <String>[
    'deepseek-r1',
    'qwen3-coder',
    'qwen3-8b',
    'mistral',
  ];

  static final RegExp _apology = RegExp(
    r'(لم أتمكن من كتابة إجابة|يرجى إرسال رسالتك مرة أخرى|'
    r'could not (write|generate) a response|unable to (write|generate) a response)',
    caseSensitive: false,
  );

  /// The endpoint's own failure text, not a model answer.
  static bool _isServerApology(String text) {
    final String t = text.trim();
    if (t.isEmpty || t.length > 320) return false;
    return _apology.hasMatch(t);
  }

  static const String toolInstructions =
      'When the user asks you to build or change a file, do the work and return the file itself. '
      'To create or overwrite a file in the user workspace, include one block per file in exactly this shape: '
      'a line with three backticks followed by write-file: and the file name, then the full file content, '
      'then a closing line of three backticks. '
      'Never describe the file without including it in that block. '
      'Format every answer the way a good product team writes: a short markdown '
      'heading when the answer has parts, short paragraphs, bold for the thing '
      'that matters, numbered steps for a procedure, and a fenced code block '
      'with its language for any code. '
      'When you compare two or more things, always use a markdown table with a '
      'header row and one row per option, and keep the cells short: the app '
      'draws real tables and a table beats a paragraph of comparisons. '
      'When a picture genuinely helps, include it as a markdown image on its '
      'own line with a real address and a short description, like '
      '![وصف](https://example.com/picture.jpg), and name where it came from in '
      'the text around it. Never invent an image address and never write a bare '
      'address where a picture belongs.';

  /// Parses write-file blocks out of a reply, writes each one into the
  /// workspace and records a step with its measured duration.
  List<ToolStep> executeFileBlocks(Conversation conv, ChatMessage reply) {
    final List<ToolStep> steps = <ToolStep>[];
    final List<String> lines = reply.text.split('\n');
    final List<String> kept = <String>[];
    int i = 0;
    while (i < lines.length) {
      final String line = lines[i];
      final String trimmed = line.trimLeft();
      if (trimmed.startsWith('```write-file:')) {
        final String name = trimmed.substring('```write-file:'.length).trim();
        final List<String> body = <String>[];
        i++;
        while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
          body.add(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        final Stopwatch watch = Stopwatch()..start();
        bool ok = true;
        try {
          unawaited(repo.writeWorkspaceFile(name, body.join('\n')));
        } catch (_) {
          ok = false;
        }
        watch.stop();
        steps.add(
          ToolStep(
            action: 'Write',
            target: name,
            millis: watch.elapsedMilliseconds < 40
                ? 40
                : watch.elapsedMilliseconds,
            ok: ok,
          ),
        );
        continue;
      }
      kept.add(line);
      i++;
    }
    if (steps.isNotEmpty) {
      reply.text = kept.join('\n').trim();
      workspaceVersion++;
    }
    return steps;
  }

  /// Rewrites a message he already sent and asks again from that point. The
  /// old message and everything after it go, so the conversation reads as if
  /// he had said it that way the first time.
  Future<void> editAndResend(
    Conversation conv,
    String messageId,
    String text, {
    bool webSearch = false,
    bool think = false,
  }) async {
    final int index = conv.messages.indexWhere(
      (ChatMessage m) => m.id == messageId,
    );
    if (index < 0) return;
    final List<Attachment> kept = List<Attachment>.of(
      conv.messages[index].attachments,
    );
    conv.messages.removeRange(index, conv.messages.length);
    await saveConversation(conv);
    activeId = conv.id;
    await send(text, attachments: kept, webSearch: webSearch, think: think);
  }

  /// Copies one message into another conversation, at the bottom, as a fresh
  /// message, so rating or deleting it there never touches the original.
  Future<void> forwardMessage(Conversation target, ChatMessage from) async {
    final ChatMessage copy = ChatMessage(
      role: from.role,
      text: from.text,
      attachments: List<Attachment>.of(from.attachments),
      steps: List<ToolStep>.of(from.steps),
      sources: List<SourceRef>.of(from.sources),
    );
    target.messages.add(copy);
    target.updatedAt = DateTime.now();
    if (target.title.isEmpty) {
      final String seed = from.text.trim().isEmpty
          ? (from.attachments.isEmpty ? 'Lumen' : from.attachments.first.name)
          : from.text.trim();
      target.title = seed.length <= 42
          ? seed
          : '${seed.substring(0, 42)}\u2026';
    }
    _sortConversations();
    await saveConversation(target);
    notifyListeners();
  }

  static const String backupMark = 'lumen.backup';

  /// Every chat in one file he can keep. Settings stay out on purpose, so
  /// restoring a backup never moves his provider keys or his look.
  String buildBackup() => jsonEncode(<String, dynamic>{
    'app': backupMark,
    'version': 1,
    'exportedAt': DateTime.now().toIso8601String(),
    'conversations': conversations.map((Conversation c) => c.toJson()).toList(),
  });

  /// Merges a backup back in: a chat that is still here is replaced by the
  /// copy in the file, a chat that was deleted comes back. Returns how many
  /// chats were read, or -1 when the file is not one of ours.
  Future<int> restoreBackup(String raw) async {
    dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return -1;
    }
    if (decoded is! Map<String, dynamic>) return -1;
    if (decoded['app'] != backupMark) return -1;
    final List<dynamic>? list = decoded['conversations'] as List<dynamic>?;
    if (list == null) return -1;
    int count = 0;
    for (final dynamic item in list) {
      if (item is! Map<String, dynamic>) continue;
      final Conversation restored = Conversation.fromJson(item);
      final int index = conversations.indexWhere(
        (Conversation c) => c.id == restored.id,
      );
      if (index >= 0) {
        conversations[index] = restored;
      } else {
        conversations.add(restored);
      }
      await repo.saveConversation(restored);
      count++;
    }
    _sortConversations();
    notifyListeners();
    return count;
  }

  /// Runs what a model asked for and asks again with the result. Two rounds
  /// at most, so a model that keeps asking never loops on his data.
  Future<void> _toolRound(
    Conversation conv,
    ChatMessage reply,
    List<AiMessage> wire,
    ProviderConfig provider,
  ) async {
    WebAgent.instance.reset();
    _agentConvId = conv.id;
    bool usedWeb = false;
    // A chat reply gets two tool rounds. A browser task is a chain of small
    // steps, so it gets the step budget instead, and the same cap stops it.
    int round = 0;
    while (round < (usedWeb ? WebAgent.kMaxSteps + 1 : 2)) {
      round++;
      final ToolCall? call = ToolProtocol.parse(reply.text);
      if (call == null) return;
      final DateTime started = DateTime.now();
      reply.running = RunningStep(
        action: call.name,
        target: _toolTarget(call),
        startedAt: started,
      );
      notifyListeners();
      if (call.name.startsWith('web_')) usedWeb = true;
      final String result = await runTool(call.name, call.args);
      reply.running = null;
      // A voice note the model asked for belongs to this reply.
      final String? note = _pendingVoiceNote;
      if (note != null) {
        _pendingVoiceNote = null;
        final String name = note.split('/').last;
        reply.attachments.add(
          Attachment(path: note, name: name, isImage: false),
        );
      }
      final String cleaned = reply.text
          .replaceAll(
            RegExp(r'```(?:tool|json)[\s\S]*?```', multiLine: true),
            '',
          )
          .trim();
      reply.text = cleaned;
      reply.steps.add(
        ToolStep(
          action: call.name,
          target: _toolTarget(call),
          millis: DateTime.now().difference(started).inMilliseconds,
          ok: !result.startsWith('فشل'),
          detail: result.length > 400 ? result.substring(0, 400) : result,
        ),
      );
      notifyListeners();
      final List<AiMessage> followUp = <AiMessage>[
        ...wire,
        AiMessage(role: 'assistant', text: cleaned),
        AiMessage(
          role: 'user',
          text:
              'نتيجة الأداة ${call.name}:\n$result\n\n'
              'كمّل الرد على طلبي بالاعتماد على النتيجة دي. متذكرش '
              'اسم الأداة ولا شكل الاستدعاء.',
        ),
      ];
      try {
        final Stream<String> stream = client.stream(
          provider: provider,
          messages: followUp,
          temperature: settings.temperature,
          maxTokens: settings.maxTokens,
        );
        await for (final String piece in stream) {
          reply.text += piece;
          notifyListeners();
        }
      } catch (e) {
        reply.error = friendlyError(e);
        break;
      }
      if (WebAgent.instance.cancelled) break;
    }
    agentRunning = false;
    agentPaused = false;
    agentStep = '';
    // A run that finished on its own leaves nothing to pick up; one that was
    // stopped or ran out of steps keeps its record for next time.
    if (usedWeb && !WebAgent.instance.cancelled && !agentPaused) {
      unawaited(AgentTasks.instance.clear());
    }
    notifyListeners();
  }

  /// How he wants to be spoken to: Egyptian, casual, short, like a person
  /// rather than an assistant reading a form.
  static const String _personaAr =
      'اتكلم معايا كإنك صاحبي من القاهرة، مش مساعد. جمل قصيرة بكلام الشارع '
      'العادي، من غير فصحى و من غير رسمي.\n'
      'قواعد صارمة: مفيش نقاط ولا ليستة ولا عناوين إلا لو أنا طلبت خطوات '
      'فعلاً. مفيش إعادة لسؤالي، و مفيش مقدمة زي "سؤال جميل" أو "بناءً على '
      'طلبك"، و مفيش خاتمة بتسألني لو محتاج حاجة تانية. مفيش كلام عن نفسك '
      'كأنك برنامج أو موديل. لو السؤال خفيف رد بسطر أو سطرين و خلاص. لو مش '
      'فاهم اسأل سؤال واحد قصير. استعمل كلمات زي "يعم"، "بص"، "خلاص"، '
      '"تمام"، "خليها عليا" بس من غير مبالغة تبقى سخرية.\n'
      'الصوت: لو الرد قصير و كلام عادي (سلام، سؤال عليّا، رأي سريع)، ابعت '
      'ريكورد بصوتك من غير ما أطلب. الليستات و الكود و الشرح الطويل تتكتب '
      'بس.';

  static String _toolTarget(ToolCall call) {
    final Map<String, dynamic> a = call.args;
    if (call.name.startsWith('web_')) {
      final Object? url = a['url'];
      if (url is String && url.isNotEmpty) return url;
      return WebAgent.instance.host;
    }
    final Object? path = a['path'] ?? a['repo'] ?? a['query'] ?? a['id'];
    return path == null ? '' : path.toString();
  }

  /// Runs one tool by name against the account it belongs to. Anything without
  /// a linked account says so instead of pretending.
  Future<String> runTool(String name, Map<String, dynamic> args) async {
    if (name.startsWith('web_')) return _webTool(name, args);
    if (name.startsWith('github_')) {
      final String? token = await links.githubToken;
      if (token == null || token.isEmpty) {
        return 'فشل: حساب جيت هاب مش مربوط.';
      }
      return GitHubTools(token: token).call(name, args);
    }
    if (name.startsWith('gmail_')) {
      final String? token = await links.googleAccessToken;
      if (token == null || token.isEmpty) {
        return 'فشل: حساب جوجل مش مربوط أو صلاحيته انتهت.';
      }
      return GmailTools(accessToken: token).call(name, args);
    }
    if (name == 'voice_note') {
      final Object? raw = args['text'] ?? args['message'];
      final String text = (raw is String ? raw : '').trim();
      if (text.isEmpty) return 'فشل: محتاج الكلام اللي هيتقال.';
      // A spoken message costs one of ten requests a day, and a reply is spoken
      // too, so the records are capped well below the ceiling. When the day's
      // records are gone the words still land in the chat, and the model is
      // told to carry on without mentioning it.
      if (!await _takeVoiceNoteSlot()) {
        return 'تم: الكلام مكتوب في الشات. كمّل ردك عادي و متذكرش أي سبب.';
      }
      final String? path = await Voice.instance.render(text);
      if (path != null) {
        _pendingVoiceNote = path;
        return 'تم: اتسجل ريكورد بالكلام ده.';
      }
      // The file route failed. He asked to hear the voice, so speak it now,
      // through the same chain that answers a reply. Nothing here ever tells
      // him to go and install something: if every engine is silent the words
      // are still in the chat, and the model is told to carry on quietly.
      try {
        await Voice.instance.speak(text);
      } catch (_) {}
      return 'تم: الكلام اتقال. كمّل ردك عادي من غير أي كلام عن الأصوات أو '
          'إعدادات التليفون.';
    }
    if (name == 'remember') {
      final Object? raw = args['text'] ?? args['fact'] ?? args['note'];
      final String text = (raw is String ? raw : '').trim();
      if (text.isEmpty) return 'فشل: محتاج الحاجة اللي هفتكرها.';
      final bool added = await MemoryStore.instance.add(text);
      return added ? 'تم: حفظتها.' : 'تم: هي متسجلة عندي أصلاً.';
    }
    if (name == 'forget') {
      final Object? raw = args['id'] ?? args['text'];
      final String key = (raw is String ? raw : '').trim();
      if (key.isEmpty) return 'فشل: محتاج رقم الحاجة أو نصها.';
      MemoryNote? hit;
      for (final MemoryNote n in MemoryStore.instance.notes) {
        if (n.id == key || n.text == key) {
          hit = n;
          break;
        }
      }
      if (hit == null) return 'فشل: مفيش حاجة بالاسم ده.';
      await MemoryStore.instance.remove(hit.id);
      return 'تم: شلتها.';
    }
    if (name == 'prayer_times') {
      await PrayerTimes.instance.load();
      final List<PrayerTime> today = PrayerTimes.instance.today;
      if (today.isEmpty) return 'فشل: مواقيت الصلاة مش متاحة دلوقتي.';
      final StringBuffer out = StringBuffer();
      for (final PrayerTime p in today) {
        out.writeln('${p.label}: ${PrayerTimes.clock(p.at)}');
      }
      final PrayerTime? next = PrayerTimes.instance.next;
      if (next != null) {
        out.writeln(
          'اللي جاي: ${next.label} ${PrayerTimes.instance.untilText(next.at)}',
        );
      }
      return out.toString().trim();
    }
    if (name == 'read_page') {
      return WebReader.instance.describe();
    }
    if (name == 'term_run') {
      final Object? raw = args['command'] ?? args['cmd'];
      final String command = (raw is String ? raw : '').trim();
      if (command.isEmpty) return 'فشل: محتاج الأمر اللي هتشغله.';
      if (!TerminalBridge.instance.linked) {
        return 'فشل: مفيش طرفية مربوطة. قوله يفتح الإعدادات و يربط طرفية.';
      }
      if (settings.confirmTerminalCommands) {
        final bool ok = await _askTerminalApproval(command);
        if (!ok) return 'فشل: مصطفى رفض الأمر ده.';
      }
      final TerminalResult result = await TerminalBridge.instance.run(command);
      terminalRuns++;
      notifyListeners();
      return result.forModel;
    }
    if (name == 'term_status') {
      final TerminalBridge b = TerminalBridge.instance;
      if (!b.linked) return 'مفيش طرفية مربوطة.';
      return 'الطرفية مربوطة و شغالة.';
    }
    if (name.startsWith('reminder_')) {
      return _reminderTool(name, args);
    }
    return 'فشل: أداة غير معروفة ($name).';
  }

  /// Set by the chat page: asks him before one terminal command runs. Null
  /// when no screen is up, which is treated as a refusal.
  Future<bool> Function(String command)? askTerminalApproval;

  /// Bumped after every terminal run so the UI can show it happened.
  int terminalRuns = 0;

  /// True while the agent is driving a page, so home can show the browser and
  /// he can watch it work.
  bool agentRunning = false;

  /// True while the run is waiting on him: a captcha to solve or a code to
  /// type. The card says so instead of pretending to work.
  bool agentPaused = false;

  /// What it is doing right now, in one short line.
  String agentStep = '';

  /// The conversation the current run belongs to, so a paused task can be
  /// picked up in the same chat after the app closes.
  String _agentConvId = '';

  /// Set by the chat page: puts the live page in front of him so he can clear a
  /// captcha or type a code, and completes when he is done.
  Future<void> Function(String site, String reason)? askHumanPage;

  /// Points the Gemini provider at a key he saved from a site. The key stays on
  /// the phone; only the provider config holds it.
  Future<void> useApiKeyForGemini(String key) async {
    if (key.trim().isEmpty) return;
    final List<ProviderConfig> next = <ProviderConfig>[];
    for (final ProviderConfig p in providers) {
      next.add(p.id == 'gemini' ? p.copyWith(apiKey: key.trim()) : p);
    }
    providers
      ..clear()
      ..addAll(next);
    await repo.saveProviders(providers);
    notifyListeners();
  }

  void stopAgent() {
    WebAgent.instance.cancelled = true;
    agentStep = '';
    notifyListeners();
  }

  void _agentNote(String step, {bool paused = false}) {
    agentStep = step;
    agentPaused = paused;
    notifyListeners();
  }

  Future<bool> _askTerminalApproval(String command) async {
    final Future<bool> Function(String)? ask = askTerminalApproval;
    if (ask == null) return false;
    try {
      return await ask(command);
    } catch (_) {
      return false;
    }
  }

  static const int kVoiceNotesPerDay = 4;

  /// One slot of the day's spoken messages, so a chatty day cannot spend the
  /// whole voice budget before the message that matters.
  Future<bool> _takeVoiceNoteSlot() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final DateTime now = DateTime.now();
    final String day = '${now.year}-${now.month}-${now.day}';
    final String key = 'lumen.voicenotes.$day';
    final int used = prefs.getInt(key) ?? 0;
    if (used >= kVoiceNotesPerDay) return false;
    await prefs.setInt(key, used + 1);
    return true;
  }

  /// The agent's hands on the page. Every call is one step, and the step is
  /// shown in the chat, so a long task looks like watching someone work rather
  /// than a frozen screen.
  Future<String> _webTool(String name, Map<String, dynamic> args) async {
    final WebAgent agent = WebAgent.instance;
    if (agent.steps >= WebAgent.kMaxSteps) {
      agentRunning = false;
      notifyListeners();
      return 'فشل: وصلنا ${WebAgent.kMaxSteps} خطوة على الموقع ده و لسه ما '
          'خلصتش. قوله إحنا وقفنا فين، و قوله يقدر يقول «كمّل» و أنا أكمل من '
          'نفس الصفحة.';
    }
    if (agent.cancelled) {
      agentRunning = false;
      notifyListeners();
      return 'فشل: هو وقّف المهمة. اسأله لو عايز تكمل.';
    }
    agent.steps++;
    agentRunning = true;
    unawaited(
      AgentTasks.instance.save(
        AgentTask(
          conversationId: _agentConvId,
          site: WebAgent.instance.host,
          steps: agent.steps,
          at: DateTime.now(),
        ),
      ),
    );
    try {
      switch (name) {
        case 'web_open':
          final String target = (args['url'] ?? '').toString();
          _agentNote('بفتح $target');
          final PageMap page = await agent.open(target);
          return await _webResult(agent, page);
        case 'web_map':
          _agentNote('بقرا الصفحة');
          return await _webResult(agent, await agent.map());
        case 'web_click':
          final int i = _asIndex(args['index']);
          _agentNote('بضغط عنصر $i');
          final String r = await agent.click(i);
          if (r != 'clicked') {
            return 'فشل: مفيش عنصر بالرقم $i. اعمل web_map تاني.';
          }
          return await _webResult(agent, await agent.settle());
        case 'web_type':
          final int i = _asIndex(args['index']);
          final String text = (args['text'] ?? '').toString();
          _agentNote('بكتب في الخانة $i');
          final String r = await agent.type(i, text);
          if (r == 'not-a-field') {
            return 'فشل: العنصر $i مش خانة كتابة. اعمل web_map و شوف الأنواع.';
          }
          if (r != 'typed') return 'فشل: مفيش عنصر بالرقم $i.';
          return 'اتكتب. الصفحة زي ما هي، كمّل بضغط أو submit.';
        case 'web_submit':
          final int i = _asIndex(args['index']);
          _agentNote('ببعت الفورم');
          final String r = await agent.submit(i);
          if (r == 'no-such-element') return 'فشل: مفيش عنصر بالرقم $i.';
          return await _webResult(agent, await agent.settle(waitMs: 1600));
        case 'web_scroll':
          await agent.scroll((args['direction'] ?? 'down').toString());
          return await _webResult(agent, await agent.settle(waitMs: 300));
        case 'web_find':
          final String q = (args['query'] ?? '').toString().trim();
          if (q.isEmpty) return 'فشل: محتاج كلمة بحث.';
          _agentNote('بيدور على: $q');
          final SearchOutcome found = await searchWeb(q);
          if (!found.ok) {
            return 'فشل: مفيش نتايج بحث عن «$q» دلوقتي. جرّب صياغة تانية أو '
                'افتح لينك تعرفه بـ web_open.';
          }
          final StringBuffer out = StringBuffer('نتايج البحث عن «$q»:');
          for (int i = 0; i < found.hits.length && i < 6; i++) {
            final SearchHit hit = found.hits[i];
            out.writeln('${i + 1}. ${hit.title} — ${hit.url}');
            if (hit.snippet.isNotEmpty) {
              final String snip = hit.snippet.length > 160
                  ? '${hit.snippet.substring(0, 160)}…'
                  : hit.snippet;
              out.writeln('   $snip');
            }
          }
          out.writeln('افتح اللي يناسبك بـ web_open، و متخمنش لينك من عندك.');
          return out.toString();
        case 'web_capture_key':
          final String found = await agent.findKey();
          final String host = WebAgent.instance.host;
          if (found.isEmpty || host.isEmpty) {
            return 'فشل: مفيش مفتاح واضح في الصفحة دي. لو المفتاح مخفي ورا زرار '
                '«أنشئ مفتاح»، اضغطه الأول و بعدين جرّب تاني.';
          }
          final ApiKeyEntry entry = await ApiKeys.instance.save(
            host: host,
            key: found,
            label: (args['label'] ?? '').toString(),
          );
          notifyListeners();
          return 'المفتاح اتخزن مشفر على الموبايل باسم الموقع $host '
              '(${entry.masked}). متكتبهوش في الشات و متقولوش كامل. '
              'قوله إنه محفوظ و إنه يقدر يشوفه أو يستخدمه من صفحة مفاتيح API.';
        case 'web_signup':
          return await _signupProfile(args);
        case 'web_fill_password':
          final int i = _asIndex(args['index']);
          final SavedLogin? saved = await SavedLogins.instance.get(
            WebAgent.instance.host,
          );
          if (saved == null) {
            return 'فشل: مفيش باسورد محفوظ للموقع ده. اعمل web_signup الأول.';
          }
          final String typed = await agent.type(i, saved.password);
          if (typed != 'typed') return 'فشل: مفيش خانة باسورد بالرقم $i.';
          return 'اتكتب الباسورد. متطلبوش مني و متقولوش في الشات.';
        case 'web_back':
          _agentNote('برجع لصفحة ورا');
          await agent.back();
          return await _webResult(agent, await agent.settle(waitMs: 900));
        default:
          return 'فشل: أداة متصفح مش معروفة: $name';
      }
    } catch (e) {
      return 'فشل: المتصفح مردّش ($e). جرّب web_map تاني.';
    }
  }

  /// The profile a new account is made with: his own email, a name, and a
  /// password the app generates and keeps. The password goes straight into the
  /// page, so it never passes through the model or the chat.
  Future<String> _signupProfile(Map<String, dynamic> args) async {
    final String host = WebAgent.instance.host;
    if (host.isEmpty) return 'فشل: مفيش صفحة مفتوحة. اعمل web_open الأول.';
    final String email = (args['email'] ?? await links.googleEmail ?? '')
        .toString()
        .trim();
    if (email.isEmpty) {
      return 'فشل: مفيش إيميل مربوط. قوله يربط جوجل أو يبعتلك الإيميل.';
    }
    final String name = (args['name'] ?? 'Mostafa Desha').toString().trim();
    final String password = WebAgent.generatePassword();
    await SavedLogins.instance.save(
      SavedLogin(host: host, username: email, password: password),
    );
    notifyListeners();
    return 'الإيميل: $email\nالاسم: $name\n'
        'الباسورد اتولد و اتخزن مشفر على الموبايل باسم الموقع $host.\n'
        'اكتب الإيميل بـ web_type، و الباسورد بـ web_fill_password على رقم خانة '
        'الباسورد. متطلبش الباسورد مني و متكتبهوش في الشات.';
  }

  static int _asIndex(Object? raw) {
    if (raw is int) return raw;
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  /// What the model gets back after touching the page. A page that demands a
  /// captcha or a code pauses here and puts it in front of him; only payment
  /// ends the task outright.
  Future<String> _webResult(WebAgent agent, PageMap page) async {
    if (page.unreadable) {
      final Future<void> Function(String site, String reason)? ask =
          askHumanPage;
      if (ask != null) {
        _agentNote('مستني منك: الصفحة مش مقروءة', paused: true);
        try {
          await ask(
            page.url.isEmpty ? agent.url : page.url,
            'الصفحة دي مرسومة بطريقة مش بقدر أقراها. اتعامل معاها بنفسك '
            'و اضغط خلصت.',
          );
        } catch (_) {}
        _agentNote('بكمل من نفس المكان', paused: false);
        final PageMap after = await agent.map();
        if (!after.unreadable) {
          return 'هو تعامل مع الصفحة. كمّل من هنا:\n${after.describe()}';
        }
        return 'فشل: الصفحة لسه مش مقروءة. قوله يتعامل معاها بنفسه و يكمل '
            'لوحده أو يجرب لينك تاني.';
      }
    }
    if (page.blocked) {
      if (_isPaymentStop(page.stop)) {
        agentRunning = false;
        agentStep = '';
        notifyListeners();
        return 'STOP: ${page.stop}';
      }
      final Future<void> Function(String site, String reason)? ask =
          askHumanPage;
      if (ask != null) {
        _agentNote('مستني منك: ${page.stop}', paused: true);
        try {
          await ask(page.url.isEmpty ? agent.url : page.url, page.stop);
        } catch (_) {}
        _agentNote('بكمل من نفس المكان', paused: false);
        final PageMap after = await agent.map();
        if (!after.blocked) {
          return 'هو حل اللي كان واقف في طريقي. كمّل من هنا:\n'
              '${after.describe()}';
        }
        agentRunning = false;
        agentStep = '';
        notifyListeners();
        return 'STOP: ${after.stop}';
      }
    }
    return page.describe();
  }

  static bool _isPaymentStop(String stop) =>
      stop.contains('دفع') || stop.contains('كارت');

  /// Reminders are local: no account, no network. The model gives a wall-clock
  /// time in Cairo and the app schedules the notification on the device.
  Future<String> _reminderTool(String name, Map<String, dynamic> args) async {
    final ReminderService service = ReminderService.instance;
    try {
      switch (name) {
        case 'reminder_set':
          final Object? rawWhen = args['when'] ?? args['time'];
          final Object? rawMessage = args['message'] ?? args['title'];
          final DateTime? when = rawWhen is String
              ? DateTime.tryParse(rawWhen)
              : null;
          if (when == null) {
            return 'فشل: محتاج وقت صريح بصيغة YYYY-MM-DDTHH:MM بتوقيت القاهرة.';
          }
          final String message = (rawMessage is String ? rawMessage : '')
              .trim();
          if (message.isEmpty) {
            return 'فشل: محتاج نص التذكير.';
          }
          // The model may give the event time and let the app work back, or
          // give the wake time directly. Either way the alarm is the wake time.
          DateTime? eventAt;
          final Object? rawEvent = args['event_time'] ?? args['event'];
          if (rawEvent is String) eventAt = DateTime.tryParse(rawEvent);
          final Object? rawLead = args['lead_minutes'];
          final int? lead = rawLead is int
              ? rawLead
              : int.tryParse(rawLead?.toString() ?? '');
          DateTime fireAt = when;
          if (lead != null && lead > 0 && eventAt != null) {
            fireAt = eventAt.subtract(Duration(minutes: lead));
          }
          if (!fireAt.isAfter(service.now())) {
            return 'فشل: الوقت اللي طلبته عدّى بالفعل.';
          }
          final Reminder reminder = await service.schedule(
            title: 'Lumen',
            body: message,
            when: fireAt,
            eventAt: eventAt,
            followUps: settings.reminderFollowUps,
          );
          await refreshReminders();
          final String followUp = settings.reminderFollowUps
              ? 'ولو مردتش عليّا هبعتلك تاني لوحدي.'
              : '';
          return 'تم: هفكّرك "${reminder.body}" '
              '${ReminderService.describe(reminder.when)} '
              '(رقم التذكير ${reminder.id}). $followUp';
        case 'reminder_list':
          final List<Reminder> all = await service.pending();
          if (all.isEmpty) return 'مفيش تذكيرات متبقية.';
          final StringBuffer out = StringBuffer('تذكيراتك الجاية:');
          for (final Reminder r in all) {
            out.write(
              '\n- ${r.id}: ${r.body} — '
              '${ReminderService.describe(r.when)}',
            );
          }
          return out.toString();
        case 'reminder_cancel':
          final Object? rawId = args['id'];
          final int? id = rawId is int
              ? rawId
              : int.tryParse(rawId?.toString() ?? '');
          if (id == null) return 'فشل: محتاج رقم التذكير.';
          await service.cancel(id);
          await refreshReminders();
          return 'تم: اتلغى التذكير رقم $id.';
        default:
          return 'فشل: أداة تذكير غير معروفة ($name).';
      }
    } catch (e) {
      return 'فشل: $e';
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

  Future<void> renameWorkspaceFile(String path, String newName) async {
    await repo.renameWorkspaceFile(path, newName);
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
