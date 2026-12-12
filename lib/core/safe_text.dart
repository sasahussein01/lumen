/// Text that is safe to show a person.
///
/// Two things must never reach the screen raw: a fenced block of source code,
/// and an internal exception string. Both have shown up in the app before, and
/// both look like a bug even when the code itself is fine.
String stripCodeBlocks(String raw) {
  String out = raw.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
  out = out.replaceAll(RegExp(r'`[^`\n]{0,400}`'), ' ');
  return out;
}

/// A short, human-shaped version of a failure message: no code, no stack, and
/// short enough to read in a details panel.
String humanError(String raw, {int max = 180}) {
  String out = stripCodeBlocks(raw);
  out = out.replaceAll(RegExp(r'\s+'), ' ').trim();
  // A wall of punctuation or a path is not an explanation.
  if (out.isEmpty) return 'حصلت مشكلة من غير تفاصيل.';
  if (out.length > max) out = '${out.substring(0, max)}…';
  return out;
}

/// True when a string is mostly source code rather than a sentence, which is
/// the case a details panel should refuse to render as an explanation.
bool looksLikeCode(String raw) {
  final String text = raw.trim();
  if (text.isEmpty) return false;
  final int codeSignals = <RegExp>[
    RegExp(r'\bdef\s+\w+\s*\('),
    RegExp(r'\bclass\s+\w+[:({]'),
    RegExp(r'\bimport\s+[\w.]+'),
    RegExp(r'\bfor\s+\w+\s+in\b'),
    RegExp(r'\bwhile\s*\('),
    RegExp(r'=>'),
    RegExp(r'\{\s*\n'),
    RegExp(r'print\('),
    RegExp(r'^\s*[\}\)]', multiLine: true),
  ].where((RegExp r) => r.hasMatch(text)).length;
  return codeSignals >= 2;
}
