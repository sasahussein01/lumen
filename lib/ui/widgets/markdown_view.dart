import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import 'file_icons.dart';
import 'syntax.dart';

enum BlockKind { paragraph, heading, code, bullets, numbered, quote, divider }

class Block {
  Block.paragraph(this.text)
    : kind = BlockKind.paragraph,
      lines = const <String>[],
      language = '',
      level = 0;
  Block.heading(this.text, this.level)
    : kind = BlockKind.heading,
      lines = const <String>[],
      language = '';
  Block.code(this.text, this.language)
    : kind = BlockKind.code,
      lines = const <String>[],
      level = 0;
  Block.list(this.lines, {required this.kind})
    : text = '',
      language = '',
      level = 0;
  Block.quote(this.text)
    : kind = BlockKind.quote,
      lines = const <String>[],
      language = '',
      level = 0;
  Block.divider()
    : kind = BlockKind.divider,
      text = '',
      lines = const <String>[],
      language = '',
      level = 0;

  final BlockKind kind;
  final String text;
  final List<String> lines;
  final String language;
  final int level;
}

List<Block> parseMarkdown(String source) {
  final List<String> lines = source.replaceAll('\r\n', '\n').split('\n');
  final List<Block> blocks = <Block>[];
  int i = 0;

  bool isBullet(String s) {
    final String t = s.trimLeft();
    return t.startsWith('- ') || t.startsWith('* ') || t.startsWith('+ ');
  }

  bool isNumbered(String s) {
    final String t = s.trimLeft();
    if (t.isEmpty) return false;
    if (t[0].compareTo('0') < 0 || t[0].compareTo('9') > 0) return false;
    final int dot = t.indexOf('. ');
    if (dot <= 0) return false;
    for (int k = 0; k < dot; k++) {
      final String c = t[k];
      if (c.compareTo('0') < 0 || c.compareTo('9') > 0) return false;
    }
    return true;
  }

  bool isSpecial(String s) {
    final String t = s.trimLeft();
    return t.startsWith('```') ||
        t.startsWith('#') ||
        isBullet(s) ||
        isNumbered(s) ||
        t.startsWith('>');
  }

  while (i < lines.length) {
    final String line = lines[i];
    final String trimmed = line.trimLeft();

    if (trimmed.startsWith('```')) {
      final String language = trimmed.substring(3).trim();
      final List<String> buf = <String>[];
      i++;
      while (i < lines.length && !lines[i].trimLeft().startsWith('```')) {
        buf.add(lines[i]);
        i++;
      }
      if (i < lines.length) i++;
      blocks.add(Block.code(buf.join('\n'), language));
      continue;
    }

    if (trimmed.startsWith('#')) {
      int level = 0;
      while (level < trimmed.length && trimmed[level] == '#') {
        level++;
      }
      if (level <= 6 && trimmed.length > level && trimmed[level] == ' ') {
        blocks.add(Block.heading(trimmed.substring(level + 1).trim(), level));
        i++;
        continue;
      }
    }

    if (trimmed == '---' || trimmed == '***' || trimmed == '___') {
      blocks.add(Block.divider());
      i++;
      continue;
    }

    if (isBullet(line)) {
      final List<String> items = <String>[];
      while (i < lines.length && isBullet(lines[i])) {
        items.add(lines[i].trimLeft().substring(2).trim());
        i++;
      }
      blocks.add(Block.list(items, kind: BlockKind.bullets));
      continue;
    }

    if (isNumbered(line)) {
      final List<String> items = <String>[];
      while (i < lines.length && isNumbered(lines[i])) {
        final String t = lines[i].trimLeft();
        items.add(t.substring(t.indexOf('. ') + 2).trim());
        i++;
      }
      blocks.add(Block.list(items, kind: BlockKind.numbered));
      continue;
    }

    if (trimmed.startsWith('>')) {
      final List<String> buf = <String>[];
      while (i < lines.length && lines[i].trimLeft().startsWith('>')) {
        buf.add(lines[i].trimLeft().substring(1).trim());
        i++;
      }
      blocks.add(Block.quote(buf.join(' ')));
      continue;
    }

    if (line.trim().isEmpty) {
      i++;
      continue;
    }

    final List<String> buf = <String>[];
    while (i < lines.length &&
        lines[i].trim().isNotEmpty &&
        !isSpecial(lines[i])) {
      buf.add(lines[i]);
      i++;
    }
    blocks.add(Block.paragraph(buf.join('\n')));
  }
  return blocks;
}

List<InlineSpan> inlineSpans(String text, TextStyle base, Color accent) {
  final List<InlineSpan> spans = <InlineSpan>[];
  final StringBuffer buf = StringBuffer();
  int i = 0;

  void flush() {
    if (buf.isNotEmpty) {
      spans.add(TextSpan(text: buf.toString(), style: base));
      buf.clear();
    }
  }

  while (i < text.length) {
    if (text[i] == '`') {
      final int end = text.indexOf('`', i + 1);
      if (end > i + 1) {
        flush();
        spans.add(
          TextSpan(
            text: text.substring(i + 1, end),
            style: base.copyWith(
              fontFamily: 'JetBrainsMono',
              fontSize: (base.fontSize ?? 15) - 0.7,
              backgroundColor: accent.withValues(alpha: 0.14),
              letterSpacing: 0.1,
            ),
          ),
        );
        i = end + 1;
        continue;
      }
    }
    if (text.startsWith('**', i)) {
      final int end = text.indexOf('**', i + 2);
      if (end > i + 2) {
        flush();
        spans.add(
          TextSpan(
            text: text.substring(i + 2, end),
            style: base.copyWith(fontWeight: FontWeight.w700),
          ),
        );
        i = end + 2;
        continue;
      }
    }
    if (text.startsWith('~~', i)) {
      final int end = text.indexOf('~~', i + 2);
      if (end > i + 2) {
        flush();
        spans.add(
          TextSpan(
            text: text.substring(i + 2, end),
            style: base.copyWith(decoration: TextDecoration.lineThrough),
          ),
        );
        i = end + 2;
        continue;
      }
    }
    if (text[i] == '*') {
      final int end = text.indexOf('*', i + 1);
      if (end > i + 1) {
        flush();
        spans.add(
          TextSpan(
            text: text.substring(i + 1, end),
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
        i = end + 1;
        continue;
      }
    }
    if (text[i] == '[') {
      final int close = text.indexOf(']', i);
      if (close > i && close + 1 < text.length && text[close + 1] == '(') {
        final int end = text.indexOf(')', close + 2);
        if (end > close) {
          flush();
          spans.add(
            TextSpan(
              text: text.substring(i + 1, close),
              style: base.copyWith(
                color: accent,
                decoration: TextDecoration.underline,
                decorationColor: accent.withValues(alpha: 0.6),
              ),
            ),
          );
          i = end + 1;
          continue;
        }
      }
    }
    buf.write(text[i]);
    i++;
  }
  flush();
  return spans;
}

class MarkdownView extends StatelessWidget {
  const MarkdownView({
    super.key,
    required this.text,
    required this.baseStyle,
    required this.accent,
    this.onSaveCode,
  });

  final String text;
  final TextStyle baseStyle;
  final Color accent;
  final void Function(String code, String language)? onSaveCode;

  @override
  Widget build(BuildContext context) {
    final List<Block> blocks = parseMarkdown(text);
    final List<Widget> children = <Widget>[];
    for (final Block block in blocks) {
      switch (block.kind) {
        case BlockKind.heading:
          final double base = baseStyle.fontSize ?? 15;
          final double size = block.level <= 1
              ? base + 8
              : block.level == 2
              ? base + 4.5
              : base + 2;
          children.add(
            Padding(
              padding: EdgeInsets.only(
                top: children.isEmpty ? 0 : 22,
                bottom: 8,
              ),
              child: Text(
                block.text,
                style: baseStyle.copyWith(
                  fontSize: size,
                  fontWeight: FontWeight.w600,
                  height: 1.28,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          );
          break;
        case BlockKind.paragraph:
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: SelectableText.rich(
                TextSpan(children: inlineSpans(block.text, baseStyle, accent)),
                style: baseStyle,
              ),
            ),
          );
          break;
        case BlockKind.bullets:
        case BlockKind.numbered:
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List<Widget>.generate(block.lines.length, (
                  int index,
                ) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SizedBox(
                          width: 26,
                          child: block.kind == BlockKind.bullets
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                )
                              : Text(
                                  '${index + 1}.',
                                  style: baseStyle.copyWith(
                                    color: accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                        Expanded(
                          child: SelectableText.rich(
                            TextSpan(
                              children: inlineSpans(
                                block.lines[index],
                                baseStyle,
                                accent,
                              ),
                            ),
                            style: baseStyle,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          );
          break;
        case BlockKind.quote:
          children.add(
            Container(
              margin: const EdgeInsets.symmetric(vertical: 14),
              padding: const EdgeInsetsDirectional.only(
                start: 18,
                end: 12,
                top: 10,
                bottom: 10,
              ),
              decoration: BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(
                    color: accent.withValues(alpha: 0.55),
                    width: 3,
                  ),
                ),
              ),
              child: SelectableText.rich(
                TextSpan(
                  children: inlineSpans(
                    block.text,
                    baseStyle.copyWith(fontStyle: FontStyle.italic),
                    accent,
                  ),
                ),
                style: baseStyle,
              ),
            ),
          );
          break;
        case BlockKind.divider:
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(
                color: baseStyle.color?.withValues(alpha: 0.15),
                height: 1,
              ),
            ),
          );
          break;
        case BlockKind.code:
          children.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: CodeBlock(
                code: block.text,
                language: block.language,
                accent: accent,
                onSave: onSaveCode,
              ),
            ),
          );
          break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

/// Code block: quiet language logo on the left of the header, copy and save on
/// the right, a hairline under the header, and a fixed line-number gutter next
/// to monospace code that always lays out left to right.
class CodeBlock extends StatefulWidget {
  const CodeBlock({
    super.key,
    required this.code,
    required this.language,
    required this.accent,
    this.onSave,
  });

  final String code;
  final String language;
  final Color accent;
  final void Function(String code, String language)? onSave;

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  bool _copied = false;
  bool _saved = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (!mounted) return;
    setState(() => _copied = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  void _save() {
    widget.onSave?.call(widget.code, widget.language);
    setState(() => _saved = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _saved = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color hairline = dark ? Palette.stroke : const Color(0x14000000);
    final List<String> lines = widget.code.split('\n');

    return Container(
      decoration: BoxDecoration(
        color: dark ? Palette.surface : Palette.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(
              children: <Widget>[
                FileTypeIcon(
                  name: widget.language.isEmpty ? 'txt' : widget.language,
                  size: 17,
                  semanticLabel: widget.language.isEmpty
                      ? 'code'
                      : widget.language,
                ),
                const Spacer(),
                _MiniAction(
                  icon: _copied
                      ? Icons.check_rounded
                      : Icons.content_copy_rounded,
                  label: _copied ? l.copied : l.copy,
                  color: _copied ? widget.accent : dim,
                  onTap: _copy,
                ),
                if (widget.onSave != null)
                  _MiniAction(
                    icon: _saved
                        ? Icons.check_rounded
                        : Icons.bookmark_add_outlined,
                    label: _saved ? l.savedToWorkspace : l.saveToWorkspace,
                    color: _saved ? widget.accent : dim,
                    onTap: _save,
                  ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: hairline),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  // The gutter stays put; only the code scrolls, and the code
                  // viewport is inset so nothing ever touches the card border.
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List<Widget>.generate(lines.length, (int i) {
                      return Text(
                        '${i + 1}',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 12,
                          height: 1.65,
                          color: dim.withValues(alpha: 0.55),
                        ),
                      );
                    }),
                  ),
                  Container(
                    width: 1,
                    margin: const EdgeInsetsDirectional.only(
                      start: 10,
                      end: 12,
                    ),
                    color: hairline,
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsetsDirectional.only(end: 12),
                      child: SelectableText.rich(
                        TextSpan(
                          children: highlightCode(
                            widget.code,
                            widget.language,
                            dark ? CodePalette.dark : CodePalette.light,
                            13,
                          ),
                        ),
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontFamily: 'JetBrainsMono',
                          fontSize: 13,
                          height: 1.65,
                          letterSpacing: 0.1,
                          color: dark ? Palette.text : Palette.textLight,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: appText(size: 11.5, weight: FontWeight.w500, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
