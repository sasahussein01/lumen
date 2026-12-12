import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import 'file_icons.dart';
import 'html_preview.dart';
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
              ? base + 9
              : block.level == 2
              ? base + 5
              : base + 2.5;
          children.add(
            Padding(
              padding: EdgeInsets.only(
                top: children.isEmpty ? 0 : 26,
                bottom: 10,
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
              padding: const EdgeInsets.symmetric(vertical: 9),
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
                    padding: const EdgeInsets.only(bottom: 8),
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

/// Code block: the full width of the message column, a quiet header carrying
/// the language mark and its name with copy and save as small icons, and the
/// code itself laid out left to right without wrapping. A line longer than the
/// card scrolls instead of breaking mid-identifier, and the trailing edge fades
/// so it is clear there is more.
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
  static const double _padH = 14;
  bool _copied = false;
  bool _saved = false;
  bool _collapsed = false;
  bool _preview = false;

  bool get _isHtml {
    final String lang = widget.language.toLowerCase().trim();
    if (lang == 'html' || lang == 'htm') return true;
    final String head = widget.code.trimLeft().toLowerCase();
    return head.startsWith('<!doctype html') || head.startsWith('<html');
  }

  String get _visible {
    if (!_collapsed) return widget.code;
    final List<String> lines = widget.code.split('\n');
    if (lines.length <= 7) return widget.code;
    return '${lines.take(7).join('\n')}\n…';
  }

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
    final Color card = dark ? Palette.surface : Palette.surfaceLight;
    final Color hairline = dark ? Palette.stroke : const Color(0x14000000);
    final Color codeColor = dark ? Palette.text : Palette.textLight;
    final String language = widget.language.trim();

    final TextStyle mono = TextStyle(
      fontFamily: 'JetBrainsMono',
      fontSize: 12.5,
      height: 1.7,
      letterSpacing: 0.1,
      color: codeColor,
    );
    final List<InlineSpan> spans = highlightCode(
      _visible,
      widget.language,
      dark ? CodePalette.dark : CodePalette.light,
      12.5,
    );

    return Container(
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 6, 6),
            child: Row(
              children: <Widget>[
                FileTypeIcon(
                  name: language.isEmpty ? 'txt' : language,
                  size: 16,
                  semanticLabel: language.isEmpty ? 'code' : language,
                ),
                const SizedBox(width: 8),
                Text(
                  language.isEmpty ? 'code' : language,
                  style: appText(
                    size: 11.5,
                    weight: FontWeight.w500,
                    color: dim,
                    letterSpacing: 0.2,
                  ),
                ),
                const Spacer(),
                if (_isHtml) ...<Widget>[
                  _Segment(
                    label: l.codeTab,
                    selected: !_preview,
                    onTap: () => setState(() => _preview = false),
                    dark: dark,
                  ),
                  const SizedBox(width: 4),
                  _Segment(
                    label: l.previewTab,
                    selected: _preview,
                    onTap: () => setState(() => _preview = true),
                    dark: dark,
                  ),
                  const SizedBox(width: 4),
                ],
                _IconAction(
                  icon: _copied
                      ? Icons.check_rounded
                      : Icons.content_copy_rounded,
                  label: _copied ? l.copied : l.copy,
                  color: _copied ? widget.accent : dim,
                  onTap: _copy,
                ),
                if (widget.onSave != null)
                  _IconAction(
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
          if (_preview && _isHtml)
            Padding(
              padding: const EdgeInsets.all(8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: HtmlPreview(html: widget.code),
              ),
            )
          else
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
              final double room = constraints.maxWidth - _padH * 2;
              final TextPainter painter = TextPainter(
                text: TextSpan(children: spans, style: mono),
                textDirection: TextDirection.ltr,
              )..layout();
              final bool overflow = painter.width > room + 0.5;
              return Stack(
                children: <Widget>[
                  // The card lives in an RTL page, but code reads left to
                  // right: without this the scroll view would open at the end
                  // of every line instead of its start.
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(_padH, 10, _padH, 12),
                      child: Text.rich(
                        TextSpan(children: spans),
                        style: mono,
                        textAlign: TextAlign.left,
                        textDirection: TextDirection.ltr,
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    end: 8,
                    bottom: 8,
                    child: Tap(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _collapsed = !_collapsed);
                      },
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: card,
                          shape: BoxShape.circle,
                          border: Border.all(color: hairline),
                        ),
                        child: Icon(
                          _collapsed
                              ? Icons.keyboard_arrow_down_rounded
                              : Icons.keyboard_arrow_up_rounded,
                          size: 18,
                          color: dim,
                        ),
                      ),
                    ),
                  ),
                  if (overflow)
                    Positioned(
                      top: 0,
                      bottom: 0,
                      right: 0,
                      width: 30,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: <Color>[card.withValues(alpha: 0), card],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A single quiet icon action, with the wording kept for screen readers and
/// hover tooltips rather than taking a line of the card.
class _IconAction extends StatelessWidget {
  const _IconAction({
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
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }
}


/// One half of the code card's الكود / معاينة switch.
class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.dark,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    return Tap(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? (dark ? Palette.surfaceHigh : const Color(0xFFE4DCCB))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: appText(
            size: 11,
            weight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? fg : dim,
          ),
        ),
      ),
    );
  }
}
