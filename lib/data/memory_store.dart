import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One thing Lumen keeps about him.
class MemoryNote {
  MemoryNote({required this.id, required this.text, required this.at});

  final String id;
  String text;
  final DateTime at;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'text': text,
    'at': at.toIso8601String(),
  };

  static MemoryNote fromJson(Map<String, dynamic> json) => MemoryNote(
    id: json['id'] as String? ?? '',
    text: json['text'] as String? ?? '',
    at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
  );
}

/// What Lumen remembers about him between conversations: the things a friend
/// would know without being told twice. It is his to read and to delete, so it
/// lives in one plain list he can open in settings, not in a hidden store.
class MemoryStore {
  MemoryStore._();

  static final MemoryStore instance = MemoryStore._();

  static const String _key = 'lumen.memory.notes';
  static const int maxNotes = 60;

  final List<MemoryNote> _notes = <MemoryNote>[];
  bool _loaded = false;

  List<MemoryNote> get notes => List<MemoryNote>.unmodifiable(_notes);

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return;
    try {
      final List<dynamic> list = jsonDecode(raw) as List<dynamic>;
      for (final dynamic e in list) {
        if (e is Map<String, dynamic>) _notes.add(MemoryNote.fromJson(e));
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(_notes.map((MemoryNote n) => n.toJson()).toList()),
    );
  }

  Future<bool> add(String text) async {
    await load();
    final String clean = text.trim();
    if (clean.isEmpty) return false;
    final String lower = clean.toLowerCase();
    if (_notes.any((MemoryNote n) => n.text.toLowerCase() == lower)) {
      return false;
    }
    _notes.insert(
      0,
      MemoryNote(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        text: clean,
        at: DateTime.now(),
      ),
    );
    while (_notes.length > maxNotes) {
      _notes.removeLast();
    }
    await _save();
    return true;
  }

  Future<void> remove(String id) async {
    await load();
    _notes.removeWhere((MemoryNote n) => n.id == id);
    await _save();
  }

  Future<void> clear() async {
    await load();
    _notes.clear();
    await _save();
  }

  /// The block that goes into the system prompt. Empty when there is nothing,
  /// so a fresh install does not get a paragraph about nothing.
  Future<String> promptBlock() async {
    await load();
    if (_notes.isEmpty) return '';
    final StringBuffer out = StringBuffer();
    out.writeln('حاجات بتعرفها عنه و بتفتكرها من قبل (استعملها زي ما الصاحب');
    out.writeln('بيعمل، من غير ما تقول إنك بتقرا من ذاكرة أو قايمة):');
    for (final MemoryNote n in _notes.take(20)) {
      out.writeln('- ${n.text}');
    }
    return out.toString().trim();
  }
}
