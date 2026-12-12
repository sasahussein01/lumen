import 'package:flutter/material.dart';

/// A small, cheap, grammar-ish highlighter. It scans the code once with a
/// character state machine and returns plain spans, so a code block costs one
/// text layout and no extra widgets. The palette is hand-picked warm and muted
/// to sit on the app's dark surface rather than a stock editor theme.
class CodePalette {
  const CodePalette({
    required this.plain,
    required this.keyword,
    required this.string,
    required this.number,
    required this.comment,
    required this.type,
    required this.function,
    required this.punctuation,
    required this.tag,
    required this.attribute,
  });

  final Color plain;
  final Color keyword;
  final Color string;
  final Color number;
  final Color comment;
  final Color type;
  final Color function;
  final Color punctuation;
  final Color tag;
  final Color attribute;

  static const CodePalette dark = CodePalette(
    plain: Color(0xFFD9D4CC),
    keyword: Color(0xFFD9A05B),
    string: Color(0xFF9CAF88),
    number: Color(0xFFC98B6B),
    comment: Color(0xFF6E6862),
    type: Color(0xFFC7A9C4),
    function: Color(0xFFD8C3A5),
    punctuation: Color(0xFF8A857E),
    tag: Color(0xFFC98B6B),
    attribute: Color(0xFFD8C3A5),
  );

  static const CodePalette light = CodePalette(
    plain: Color(0xFF2A2723),
    keyword: Color(0xFF9A5B12),
    string: Color(0xFF4E6B3A),
    number: Color(0xFF9B4A2F),
    comment: Color(0xFF8A857E),
    type: Color(0xFF6C4A78),
    function: Color(0xFF7A5A2E),
    punctuation: Color(0xFF6B6660),
    tag: Color(0xFF9B4A2F),
    attribute: Color(0xFF7A5A2E),
  );
}

const Set<String> _kKeywords = <String>{
  // shared
  'if', 'else', 'for', 'while', 'do', 'switch', 'case', 'default', 'break', 'continue',
  'return', 'try', 'catch', 'finally', 'throw', 'new', 'delete', 'in', 'of', 'is', 'as',
  'class', 'extends', 'implements', 'with', 'mixin', 'enum', 'interface', 'abstract',
  'void', 'var', 'final', 'const', 'static', 'late', 'required', 'async', 'await', 'yield',
  'import', 'from', 'library', 'part', 'show', 'hide',
  'true', 'false', 'null', 'this', 'super', 'get', 'set', 'operator',
  // python / shell / yaml
  'def', 'elif', 'except', 'lambda', 'pass', 'raise', 'global', 'nonlocal', 'assert', 'del',
  'and', 'or', 'not', 'None', 'True', 'False', 'print',
  'function', 'let', 'typeof', 'instanceof', 'public', 'private', 'protected', 'readonly',
  'echo', 'then', 'fi', 'done', 'export', 'source', 'local',
  'uses', 'steps', 'jobs', 'run',
};

const Set<String> _kTypes = <String>{
  'String', 'int', 'double', 'bool', 'num', 'List', 'Map', 'Set', 'Future', 'Stream',
  'Widget', 'BuildContext', 'Object', 'dynamic', 'never',
  'number', 'string', 'boolean', 'any', 'unknown', 'Promise', 'Array',
  'str', 'bytes', 'float', 'dict', 'list', 'tuple',
};

List<TextSpan> highlightCode(String code, String language, CodePalette p, double fontSize) {
  final String lang = language.toLowerCase();
  final bool hashComments = lang.contains('py') ||
      lang.contains('sh') ||
      lang.contains('bash') ||
      lang.contains('yaml') ||
      lang.contains('yml');
  final bool html = lang.contains('html') || lang.contains('xml');
  final bool css = lang.contains('css');

  final List<TextSpan> spans = <TextSpan>[];
  final StringBuffer buf = StringBuffer();

  void emit(Color color) {
    if (buf.isEmpty) return;
    spans.add(TextSpan(
      text: buf.toString(),
      style: TextStyle(color: color, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
    ));
    buf.clear();
  }

  bool isWordStart(String c) {
    final int u = c.codeUnitAt(0);
    return (u >= 65 && u <= 90) || (u >= 97 && u <= 122) || c == '_' || c == r'$';
  }

  bool isWordPart(String c) {
    final int u = c.codeUnitAt(0);
    return isWordStart(c) || (u >= 48 && u <= 57);
  }

  bool isDigit(String c) {
    final int u = c.codeUnitAt(0);
    return u >= 48 && u <= 57;
  }

  int i = 0;
  while (i < code.length) {
    final String c = code[i];

    // comments
    if (!html && !css && code.startsWith('//', i)) {
      emit(p.plain);
      final int end = code.indexOf('\n', i);
      final int stop = end == -1 ? code.length : end;
      spans.add(TextSpan(
        text: code.substring(i, stop),
        style: TextStyle(color: p.comment, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
      ));
      i = stop;
      continue;
    }
    if (hashComments && c == '#') {
      emit(p.plain);
      final int end = code.indexOf('\n', i);
      final int stop = end == -1 ? code.length : end;
      spans.add(TextSpan(
        text: code.substring(i, stop),
        style: TextStyle(color: p.comment, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
      ));
      i = stop;
      continue;
    }
    if (code.startsWith('/*', i)) {
      emit(p.plain);
      final int end = code.indexOf('*/', i + 2);
      final int stop = end == -1 ? code.length : end + 2;
      spans.add(TextSpan(
        text: code.substring(i, stop),
        style: TextStyle(color: p.comment, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
      ));
      i = stop;
      continue;
    }
    if (html && code.startsWith('<!--', i)) {
      emit(p.plain);
      final int end = code.indexOf('-->', i + 4);
      final int stop = end == -1 ? code.length : end + 3;
      spans.add(TextSpan(
        text: code.substring(i, stop),
        style: TextStyle(color: p.comment, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
      ));
      i = stop;
      continue;
    }

    // strings
    if (c == '"' || c == "'" || c == '`') {
      emit(p.plain);
      final String quote = c;
      int j = i + 1;
      while (j < code.length) {
        if (code[j] == r'\') {
          j += 2;
          continue;
        }
        if (code[j] == quote) {
          j++;
          break;
        }
        if (code[j] == '\n' && quote != '`') break;
        j++;
      }
      spans.add(TextSpan(
        text: code.substring(i, j),
        style: TextStyle(color: p.string, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
      ));
      i = j;
      continue;
    }

    // numbers
    if (isDigit(c)) {
      emit(p.plain);
      int j = i;
      while (j < code.length && (isDigit(code[j]) || code[j] == '.' || code[j] == '_')) {
        j++;
      }
      spans.add(TextSpan(
        text: code.substring(i, j),
        style: TextStyle(color: p.number, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
      ));
      i = j;
      continue;
    }

    // html tags
    if (html && c == '<') {
      emit(p.plain);
      int j = i + 1;
      if (j < code.length && code[j] == '/') j++;
      final int nameStart = j;
      while (j < code.length && (isWordPart(code[j]) || code[j] == '-')) {
        j++;
      }
      spans.add(TextSpan(
        text: code.substring(i, nameStart),
        style: TextStyle(color: p.punctuation, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
      ));
      if (j > nameStart) {
        spans.add(TextSpan(
          text: code.substring(nameStart, j),
          style: TextStyle(color: p.tag, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
        ));
      }
      i = j;
      continue;
    }

    // identifiers
    if (isWordStart(c)) {
      emit(p.plain);
      int j = i;
      while (j < code.length && isWordPart(code[j])) {
        j++;
      }
      final String word = code.substring(i, j);
      Color color = p.plain;
      if (_kKeywords.contains(word)) {
        color = p.keyword;
      } else if (_kTypes.contains(word)) {
        color = p.type;
      } else {
        int k = j;
        while (k < code.length && code[k] == ' ') {
          k++;
        }
        if (k < code.length && code[k] == '(') color = p.function;
      }
      spans.add(TextSpan(
        text: word,
        style: TextStyle(color: color, fontFamily: 'JetBrainsMono', fontSize: fontSize, height: 1.65),
      ));
      i = j;
      continue;
    }

    if ('{}()[];:,.=+-*/<>!&|'.contains(c)) {
      buf.write(c);
      emit(p.punctuation);
      i++;
      continue;
    }

    buf.write(c);
    i++;
  }
  emit(p.plain);
  return spans;
}
