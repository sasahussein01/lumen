import 'package:flutter/material.dart';

enum AccentChoice { sand, clay, amber, sage, rose }

enum QualityChoice { premium, standard, minimal }

@immutable
class AppSettings {
  const AppSettings({
    this.userName = 'Mostafa',
    this.userBio = '',
    this.avatarPath,
    this.language = 'system',
    this.themeMode = ThemeMode.dark,
    this.accent = AccentChoice.sand,
    this.quality = QualityChoice.premium,
    this.animations = true,
    this.fontScale = 1.0,
    this.defaultSystemPrompt = '',
    this.streaming = true,
    this.temperature = 0.7,
    this.maxTokens = 2048,
    this.confirmTerminalCommands = false,
    this.autoTitle = true,
    this.haptics = true,
    this.imageQuality = 85,
    this.providerId = 'free-ai',
    this.model = 'qwen7b',
    this.reminderFollowUps = true,
    this.speakReplies = false,
    this.prayerAlerts = false,
  });

  final String userName;
  final String userBio;
  final String? avatarPath;
  final String language; // system | ar | en
  final ThemeMode themeMode;
  final AccentChoice accent;
  final QualityChoice quality;
  final bool animations;
  final double fontScale;
  final String defaultSystemPrompt;
  final bool streaming;
  final double temperature;
  final int maxTokens;

  /// Off by default: he approves the terminal once when he links it. On, the
  /// app asks before every single command.
  final bool confirmTerminalCommands;
  final bool autoTitle;
  final bool haptics;
  final int imageQuality;
  final String providerId;
  final String model;

  /// A reminder that he does not answer follows up twice more on its own.
  final bool reminderFollowUps;

  /// Read every reply out loud as it finishes, without him tapping speaker.
  final bool speakReplies;

  /// The adhan: the five prayer times ring with the app closed.
  final bool prayerAlerts;

  AppSettings copyWith({
    String? userName,
    String? userBio,
    String? avatarPath,
    bool clearAvatar = false,
    String? language,
    ThemeMode? themeMode,
    AccentChoice? accent,
    QualityChoice? quality,
    bool? animations,
    double? fontScale,
    String? defaultSystemPrompt,
    bool? streaming,
    double? temperature,
    int? maxTokens,
    bool? confirmTerminalCommands,
    bool? autoTitle,
    bool? haptics,
    int? imageQuality,
    String? providerId,
    String? model,
    bool? reminderFollowUps,
    bool? speakReplies,
    bool? prayerAlerts,
  }) {
    return AppSettings(
      userName: userName ?? this.userName,
      userBio: userBio ?? this.userBio,
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
      language: language ?? this.language,
      themeMode: themeMode ?? this.themeMode,
      accent: accent ?? this.accent,
      quality: quality ?? this.quality,
      animations: animations ?? this.animations,
      fontScale: fontScale ?? this.fontScale,
      defaultSystemPrompt: defaultSystemPrompt ?? this.defaultSystemPrompt,
      streaming: streaming ?? this.streaming,
      temperature: temperature ?? this.temperature,
      maxTokens: maxTokens ?? this.maxTokens,
      confirmTerminalCommands:
          confirmTerminalCommands ?? this.confirmTerminalCommands,
      autoTitle: autoTitle ?? this.autoTitle,
      haptics: haptics ?? this.haptics,
      imageQuality: imageQuality ?? this.imageQuality,
      providerId: providerId ?? this.providerId,
      model: model ?? this.model,
      reminderFollowUps: reminderFollowUps ?? this.reminderFollowUps,
      speakReplies: speakReplies ?? this.speakReplies,
      prayerAlerts: prayerAlerts ?? this.prayerAlerts,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'userName': userName,
    'userBio': userBio,
    'avatarPath': avatarPath,
    'language': language,
    'themeMode': themeMode.name,
    'accent': accent.name,
    'quality': quality.name,
    'animations': animations,
    'fontScale': fontScale,
    'defaultSystemPrompt': defaultSystemPrompt,
    'streaming': streaming,
    'temperature': temperature,
    'maxTokens': maxTokens,
    'confirmTerminalCommands': confirmTerminalCommands,
    'autoTitle': autoTitle,
    'haptics': haptics,
    'imageQuality': imageQuality,
    'providerId': providerId,
    'model': model,
    'reminderFollowUps': reminderFollowUps,
    'speakReplies': speakReplies,
    'prayerAlerts': prayerAlerts,
  };

  static AppSettings fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AppSettings();
    const AppSettings d = AppSettings();
    return AppSettings(
      userName: json['userName'] as String? ?? d.userName,
      userBio: json['userBio'] as String? ?? d.userBio,
      avatarPath: json['avatarPath'] as String?,
      language: json['language'] as String? ?? d.language,
      themeMode: ThemeMode.values.firstWhere(
        (ThemeMode m) => m.name == json['themeMode'],
        orElse: () => d.themeMode,
      ),
      accent: AccentChoice.values.firstWhere(
        (AccentChoice a) => a.name == json['accent'],
        orElse: () => d.accent,
      ),
      quality: QualityChoice.values.firstWhere(
        (QualityChoice q) => q.name == json['quality'],
        orElse: () => d.quality,
      ),
      animations: json['animations'] as bool? ?? d.animations,
      fontScale: (json['fontScale'] as num?)?.toDouble() ?? d.fontScale,
      defaultSystemPrompt:
          json['defaultSystemPrompt'] as String? ?? d.defaultSystemPrompt,
      streaming: json['streaming'] as bool? ?? d.streaming,
      temperature: (json['temperature'] as num?)?.toDouble() ?? d.temperature,
      maxTokens: (json['maxTokens'] as num?)?.toInt() ?? d.maxTokens,
      confirmTerminalCommands:
          json['confirmTerminalCommands'] as bool? ?? d.confirmTerminalCommands,
      autoTitle: json['autoTitle'] as bool? ?? d.autoTitle,
      haptics: json['haptics'] as bool? ?? d.haptics,
      imageQuality: (json['imageQuality'] as num?)?.toInt() ?? d.imageQuality,
      providerId: json['providerId'] as String? ?? d.providerId,
      model: json['model'] as String? ?? d.model,
      reminderFollowUps:
          json['reminderFollowUps'] as bool? ?? d.reminderFollowUps,
      speakReplies: json['speakReplies'] as bool? ?? d.speakReplies,
      prayerAlerts: json['prayerAlerts'] as bool? ?? d.prayerAlerts,
    );
  }
}
