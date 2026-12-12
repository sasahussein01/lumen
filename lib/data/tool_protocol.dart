import 'dart:convert';

import 'gmail_tools.dart';
import 'github_tools.dart';

/// One tool the model asked for.
class ToolCall {
  const ToolCall(this.name, this.args);

  final String name;
  final Map<String, dynamic> args;
}

/// The bridge for providers that have no function calling of their own: the
/// model is told to answer with a single fenced block when it wants a tool, and
/// the app runs it and hands the result back in the next turn. That keeps one
/// protocol working on every provider he can pick.
class ToolProtocol {
  /// Parses the first tool call in a reply, or null when there is none.
  static ToolCall? parse(String text) {
    final RegExp fenced = RegExp(
      r'```(?:tool|json)\s*(\{[\s\S]*?\})\s*```',
      multiLine: true,
    );
    final Match? m = fenced.firstMatch(text);
    final String? candidate = m?.group(1) ?? _bareJson(text);
    if (candidate == null) return null;
    try {
      final Object? decoded = jsonDecode(candidate);
      if (decoded is! Map<String, dynamic>) return null;
      final Object? name = decoded['tool'] ?? decoded['name'];
      if (name is! String || name.isEmpty) return null;
      final Object? args = decoded['args'] ?? decoded['arguments'];
      return ToolCall(
        name,
        args is Map<String, dynamic> ? args : <String, dynamic>{},
      );
    } catch (_) {
      return null;
    }
  }

  /// A last-resort read for a model that forgets the fence.
  static String? _bareJson(String text) {
    final int start = text.indexOf('{"tool"');
    if (start < 0) return null;
    int depth = 0;
    for (int i = start; i < text.length; i++) {
      final String ch = text[i];
      if (ch == '{') depth++;
      if (ch == '}') {
        depth--;
        if (depth == 0) return text.substring(start, i + 1);
      }
    }
    return null;
  }

  /// The system-prompt section: which tools exist and exactly how to ask for
  /// one. Only the tools whose account is linked are described, so the model is
  /// never invited to call something that will fail.
  static String instructions({
    required bool gmail,
    required bool github,
    required String language,
  }) {
    if (!gmail && !github) return '';
    final StringBuffer out = StringBuffer();
    out.writeln('Tools you can use. To call one, reply with only a fenced');
    out.writeln('block like this and nothing else:');
    out.writeln('```tool');
    out.writeln('{"tool":"<name>","args":{...}}');
    out.writeln('```');
    out.writeln(
      'The app runs it and sends you the result, then you answer in '
      '${language.isEmpty ? 'the user language' : language}.',
    );
    if (gmail) {
      out.writeln();
      out.writeln('Gmail:');
      for (final Map<String, dynamic> fn in GmailTools.schemas) {
        final Map<String, dynamic> f = fn['function'] as Map<String, dynamic>;
        out.writeln('- ${f['name']}: ${f['description']}');
        out.writeln('  args: ${_args(f)}');
      }
    }
    if (github) {
      out.writeln();
      out.writeln('GitHub:');
      for (final Map<String, dynamic> fn in GitHubTools.schemas) {
        final Map<String, dynamic> f = fn['function'] as Map<String, dynamic>;
        out.writeln('- ${f['name']}: ${f['description']}');
        out.writeln('  args: ${_args(f)}');
      }
    }
    return out.toString().trim();
  }

  static String _args(Map<String, dynamic> fn) {
    final Map<String, dynamic> params =
        (fn['parameters'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final Map<String, dynamic> props =
        (params['properties'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final List<dynamic> required =
        (params['required'] as List<dynamic>?) ?? <dynamic>[];
    return props.keys
        .map(
          (String k) =>
              required.contains(k) ? '$k (required)' : k,
        )
        .join(', ');
  }
}
