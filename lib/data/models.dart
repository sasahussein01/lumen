import 'dart:math' as math;

enum Role { user, assistant }

String newId() {
  final int micros = DateTime.now().microsecondsSinceEpoch;
  final int rnd = math.Random().nextInt(1 << 20);
  return '${micros}_$rnd';
}

class Attachment {
  Attachment({required this.path, required this.name, required this.isImage});

  final String path;
  final String name;
  final bool isImage;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'path': path,
    'name': name,
    'isImage': isImage,
  };

  static Attachment fromJson(Map<String, dynamic> json) => Attachment(
    path: json['path'] as String? ?? '',
    name: json['name'] as String? ?? '',
    isImage: json['isImage'] as bool? ?? false,
  );
}

class ToolStep {
  ToolStep({
    required this.action,
    required this.target,
    required this.millis,
    this.ok = true,
    this.detail,
  });

  final String action;
  final String target;
  final int millis;
  final bool ok;
  final String? detail;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'action': action,
    'target': target,
    'millis': millis,
    'ok': ok,
    if (detail != null) 'detail': detail,
  };

  static ToolStep fromJson(Map<String, dynamic> json) => ToolStep(
    action: json['action'] as String? ?? '',
    target: json['target'] as String? ?? '',
    millis: (json['millis'] as num?)?.toInt() ?? 0,
    ok: json['ok'] as bool? ?? true,
    detail: json['detail'] as String?,
  );
}

/// A page the answer was built from, shown under a reply that used search.
class SourceRef {
  const SourceRef({required this.title, required this.url});

  final String title;
  final String url;

  String get domain {
    try {
      return Uri.parse(url).host.replaceFirst('www.', '');
    } catch (_) {
      return '';
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title,
    'url': url,
  };

  static SourceRef fromJson(Map<String, dynamic> json) => SourceRef(
    title: json['title'] as String? ?? '',
    url: json['url'] as String? ?? '',
  );
}

/// A step the app is in the middle of: what it is doing and when it started.
/// It is not stored; it exists so the row can tick while the work happens.
class RunningStep {
  RunningStep({
    required this.action,
    required this.target,
    required this.startedAt,
  });

  final String action;
  final String target;
  final DateTime startedAt;
}

class ChatMessage {
  ChatMessage({
    String? id,
    required this.role,
    this.text = '',
    DateTime? createdAt,
    List<Attachment>? attachments,
    List<ToolStep>? steps,
    this.streaming = false,
    this.error,
    List<SourceRef>? sources,
    this.feedback,
    this.starred = false,
    this.cutOff = false,
  }) : id = id ?? newId(),
       createdAt = createdAt ?? DateTime.now(),
       attachments = attachments ?? <Attachment>[],
       steps = steps ?? <ToolStep>[],
       sources = sources ?? <SourceRef>[];

  final String id;
  final Role role;
  String text;
  final DateTime createdAt;

  // One local presentation beat. Deliberately not serialized.
  bool showSendMotion = false;

  /// The step being run right now, so the row can show a live timer instead of
  /// appearing only once it has finished. Not serialized: a reload has no work
  /// in flight.
  RunningStep? running;

  final List<Attachment> attachments;
  final List<ToolStep> steps;
  bool streaming;
  String? error;

  /// When the reply stopped streaming, so the UI can say how long it thought.
  DateTime? doneAt;

  /// 1 for a thumbs up, -1 for a thumbs down, null when not rated. Saved with
  /// the message, so the rating survives a restart.
  int? feedback;

  /// Kept in the saved list, out of the conversation's way.
  bool starred;

  /// True when the provider said it stopped because it hit the length limit,
  /// so the answer ends mid-thought. The chat says so and offers to continue
  /// instead of letting a cut reply look finished.
  bool cutOff = false;

  /// Pages the reply was built from when live search ran for this message.
  final List<SourceRef> sources;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'role': role.name,
    'text': text,
    'createdAt': createdAt.toIso8601String(),
    'attachments': attachments.map((Attachment a) => a.toJson()).toList(),
    'steps': steps.map((ToolStep s) => s.toJson()).toList(),
    if (feedback != null) 'feedback': feedback,
    if (starred) 'starred': true,
    if (cutOff) 'cutOff': true,
    if (sources.isNotEmpty)
      'sources': sources.map((SourceRef s) => s.toJson()).toList(),
  };

  static ChatMessage fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String?,
    role: (json['role'] as String?) == 'user' ? Role.user : Role.assistant,
    text: json['text'] as String? ?? '',
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    attachments: (json['attachments'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic e) => Attachment.fromJson(e as Map<String, dynamic>))
        .toList(),
    steps: (json['steps'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic e) => ToolStep.fromJson(e as Map<String, dynamic>))
        .toList(),
    feedback: (json['feedback'] as num?)?.toInt(),
    starred: json['starred'] as bool? ?? false,
    cutOff: json['cutOff'] as bool? ?? false,
    sources: (json['sources'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic e) => SourceRef.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class Conversation {
  Conversation({
    String? id,
    this.title = '',
    this.systemPrompt = '',
    DateTime? createdAt,
    DateTime? updatedAt,
    List<ChatMessage>? messages,
    this.providerId = '',
    this.model = '',
    this.pinned = false,
    this.draft = '',
    this.archived = false,
  }) : id = id ?? newId(),
       createdAt = createdAt ?? DateTime.now(),
       updatedAt = updatedAt ?? DateTime.now(),
       messages = messages ?? <ChatMessage>[];

  final String id;
  String title;
  String systemPrompt;
  final DateTime createdAt;
  DateTime updatedAt;
  final List<ChatMessage> messages;
  String providerId;
  String model;
  bool pinned;

  /// What he has typed and not sent yet, kept with the conversation so leaving
  /// the chat does not throw it away.
  String draft;

  /// Out of the way but not deleted: archived chats live on their own page.
  bool archived;

  ChatMessage? get lastMessage => messages.isEmpty ? null : messages.last;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'systemPrompt': systemPrompt,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'providerId': providerId,
    'model': model,
    'pinned': pinned,
    'draft': draft,
    'archived': archived,
    'messages': messages.map((ChatMessage m) => m.toJson()).toList(),
  };

  static Conversation fromJson(Map<String, dynamic> json) => Conversation(
    id: json['id'] as String?,
    title: json['title'] as String? ?? '',
    systemPrompt: json['systemPrompt'] as String? ?? '',
    createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    providerId: json['providerId'] as String? ?? '',
    model: json['model'] as String? ?? '',
    pinned: json['pinned'] as bool? ?? false,
    draft: json['draft'] as String? ?? '',
    archived: json['archived'] as bool? ?? false,
    messages: (json['messages'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic e) => ChatMessage.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class ProviderConfig {
  ProviderConfig({
    required this.id,
    required this.kind,
    required this.name,
    this.baseUrl = '',
    this.apiKey = '',
    this.model = '',
    List<String>? models,
  }) : models = models ?? <String>[];

  final String id;
  final String kind; // 'freeai' | 'openai' | 'florate'
  final String name;
  final String baseUrl;
  final String apiKey;
  final String model;
  final List<String> models;

  bool get isFreeAi => kind == 'freeai';

  /// Gemini's own API shape: contents, systemInstruction, SSE.
  bool get isGemini => kind == 'gemini';

  /// The ChatBox / Florate endpoint: token first, then a streamed reply.
  bool get isFlorate => kind == 'florate';

  /// Which search engine its func_scopes should ask for.
  String get searchModel =>
      isFlorate && models.contains('sonar-pro') ? 'sonar-pro' : 'sonar';

  /// Present so the file scope can be switched on per provider without a
  /// rebuild.
  String get fileScope => isFlorate ? 'v3' : '';

  ProviderConfig copyWith({
    String? name,
    String? baseUrl,
    String? apiKey,
    String? model,
    List<String>? models,
  }) {
    return ProviderConfig(
      id: id,
      kind: kind,
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      apiKey: apiKey ?? this.apiKey,
      model: model ?? this.model,
      models: models ?? this.models,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'kind': kind,
    'name': name,
    'baseUrl': baseUrl,
    'apiKey': apiKey,
    'model': model,
    'models': models,
  };

  static ProviderConfig fromJson(Map<String, dynamic> json) => ProviderConfig(
    id: json['id'] as String? ?? newId(),
    kind: json['kind'] as String? ?? 'openai',
    name: json['name'] as String? ?? 'Provider',
    baseUrl: json['baseUrl'] as String? ?? '',
    apiKey: json['apiKey'] as String? ?? '',
    model: json['model'] as String? ?? '',
    models: (json['models'] as List<dynamic>? ?? <dynamic>[])
        .map((dynamic e) => e.toString())
        .toList(),
  );
}

final ProviderConfig kFlorateProvider = ProviderConfig(
  id: 'florate',
  kind: 'florate',
  name: 'ChatBox',
  baseUrl: 'https://api.florate.io',
  model: 'resp_gpt-6-luna-lab',
  models: <String>[
    'resp_gpt-6-luna-lab',
    'gemini-3-flash-lab',
    'gpt-4o-mini-lab',
    'resp_gpt-5.1-chat',
  ],
);

/// The Gemini key, compiled in from a private repo secret at build time. It is
/// the same key the Egyptian voice uses; it never appears in the source.
const String kGeminiKey = String.fromEnvironment('LUMEN_GEMINI_KEY');

/// Text chat on his own Gemini free tier. It is first in the list because the
/// keyless endpoint can run out of credits and leave the app with nothing to
/// say.
final ProviderConfig kGeminiProvider = ProviderConfig(
  id: 'gemini',
  kind: 'gemini',
  name: 'Gemini',
  baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
  apiKey: kGeminiKey,
  model: 'gemini-3.8-flash',
  models: <String>[
    'gemini-3.8-flash',
    'gemini-3.5-flash',
    'gemini-3.1-flash-lite',
  ],
);

final ProviderConfig kFreeAiProvider = ProviderConfig(
  id: 'free-ai',
  kind: 'freeai',
  name: 'Free.ai',
  baseUrl: 'https://api.free.ai/v1',
  model: 'qwen7b',
  models: <String>['qwen7b', 'qwen-coder'],
);
