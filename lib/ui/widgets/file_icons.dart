import 'package:flutter/material.dart';

/// Ready-made file-type logos (devicon, MIT) mapped from a file name or a
/// language label. Assets live in assets/fileicons and are drawn from disk, so
/// nothing here touches the network.
const Map<String, String> kFileIconAssets = <String, String>{
  'html': 'assets/fileicons/html.png',
  'css': 'assets/fileicons/css.png',
  'js': 'assets/fileicons/js.png',
  'ts': 'assets/fileicons/ts.png',
  'json': 'assets/fileicons/json.png',
  'py': 'assets/fileicons/py.png',
  'md': 'assets/fileicons/md.png',
  'sh': 'assets/fileicons/sh.png',
  'yaml': 'assets/fileicons/yaml.png',
  'dart': 'assets/fileicons/dart.png',
};

String? fileIconKey(String nameOrLanguage) {
  final String n = nameOrLanguage.toLowerCase().trim();
  if (n.isEmpty) return null;
  final String ext = n.contains('.') ? n.split('.').last : n;
  switch (ext) {
    case 'html':
    case 'htm':
    case 'html5':
      return 'html';
    case 'css':
    case 'css3':
    case 'scss':
    case 'sass':
      return 'css';
    case 'js':
    case 'mjs':
    case 'cjs':
    case 'javascript':
      return 'js';
    case 'ts':
    case 'tsx':
    case 'typescript':
      return 'ts';
    case 'json':
    case 'jsonc':
      return 'json';
    case 'py':
    case 'python':
      return 'py';
    case 'md':
    case 'markdown':
      return 'md';
    case 'sh':
    case 'bash':
    case 'zsh':
    case 'shell':
      return 'sh';
    case 'yaml':
    case 'yml':
      return 'yaml';
    case 'dart':
      return 'dart';
    default:
      return null;
  }
}

/// Small file-type logo. Falls back to a generic ready-made glyph when the
/// extension has no logo, so a row never renders an empty box.
class FileTypeIcon extends StatelessWidget {
  const FileTypeIcon({
    super.key,
    required this.name,
    this.size = 18,
    this.semanticLabel,
  });

  final String name;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final String? key = fileIconKey(name);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Widget child = key == null
        ? Icon(
            Icons.description_outlined,
            size: size,
            color: dark ? const Color(0xFFA9A39B) : const Color(0xFF6B6660),
          )
        : Image.asset(
            kFileIconAssets[key]!,
            width: size,
            height: size,
            cacheWidth: (size * 3).round(),
            filterQuality: FilterQuality.medium,
            errorBuilder:
                (BuildContext context, Object error, StackTrace? stack) => Icon(
                  Icons.description_outlined,
                  size: size,
                  color: dark
                      ? const Color(0xFFA9A39B)
                      : const Color(0xFF6B6660),
                ),
          );
    return Semantics(label: semanticLabel ?? name, child: child);
  }
}
