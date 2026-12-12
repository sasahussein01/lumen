import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Where a run stopped, so a task that paused on a captcha and got closed with
/// the app is not lost. One record at a time: the newest unfinished task.
class AgentTask {
  const AgentTask({
    required this.conversationId,
    required this.site,
    required this.steps,
    required this.at,
  });

  final String conversationId;
  final String site;
  final int steps;
  final DateTime at;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'conv': conversationId,
    'site': site,
    'steps': steps,
    'at': at.millisecondsSinceEpoch,
  };

  static AgentTask? fromJson(Map<String, dynamic> d) {
    final String conv = d['conv'] as String? ?? '';
    if (conv.isEmpty) return null;
    return AgentTask(
      conversationId: conv,
      site: d['site'] as String? ?? '',
      steps: (d['steps'] as num?)?.toInt() ?? 0,
      at: DateTime.fromMillisecondsSinceEpoch(
        (d['at'] as num?)?.toInt() ?? 0,
      ),
    );
  }
}

class AgentTasks {
  AgentTasks._();

  static final AgentTasks instance = AgentTasks._();

  static const String _key = 'lumen.agent.paused';

  AgentTask? _debug;

  void debugSet(AgentTask? task) => _debug = task;

  Future<AgentTask?> read() async {
    if (_debug != null) return _debug;
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      final String? raw = p.getString(_key);
      if (raw == null || raw.isEmpty) return null;
      return AgentTask.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(AgentTask task) async {
    if (_debug != null) return;
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode(task.toJson()));
    } catch (_) {}
  }

  Future<void> clear() async {
    if (_debug != null) return;
    try {
      final SharedPreferences p = await SharedPreferences.getInstance();
      await p.remove(_key);
    } catch (_) {}
  }
}
