import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import '../state/app_state.dart';
import 'settings/settings_page.dart';
import 'widgets/common.dart';
import 'widgets/file_icons.dart';

class WorkspacePage extends StatelessWidget {
  const WorkspacePage({super.key, required this.state});

  final AppState state;

  String _size(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _add(BuildContext context) async {
    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    await state.repo.importWorkspaceFile(File(file.path), file.name);
    state.bumpWorkspace();
  }

  Future<void> _preview(BuildContext context, File file) async {
    final L10n l = L10nScope.of(context);
    final String name = file.path.split(Platform.pathSeparator).last;
    final bool isImage =
        name.toLowerCase().endsWith('.png') ||
        name.toLowerCase().endsWith('.jpg') ||
        name.toLowerCase().endsWith('.jpeg') ||
        name.toLowerCase().endsWith('.webp');
    await GlassModalSheet.show<void>(
      context: context,
      surfaceStyle: GlassSurfaceStyle.solid,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(name, style: appText(size: 17, weight: FontWeight.w600)),
              const SizedBox(height: 14),
              if (isImage)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.file(file, height: 280, fit: BoxFit.contain),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      file.readAsStringSync(),
                      style: const TextStyle(
                        fontFamily: 'JetBrainsMono',
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              GlassButton(
                icon: const Icon(Icons.check_rounded, size: 17),
                label: l.done,
                style: GlassButtonStyle.prominent,
                onTap: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color accent = accentColorOf(
      state.settings.accent,
      dark: Theme.of(context).brightness == Brightness.dark,
    );

    return AnimatedBuilder(
      animation: state,
      builder: (BuildContext context, Widget? child) {
        final List<File> files = state.workspaceFiles;
        return SettingsScaffold(
          title: l.workspace,
          accent: accent,
          actions: <Widget>[
            GlassIconButton(
              icon: const Icon(Icons.add_rounded, size: 20),
              onPressed: () => _add(context),
              buttonSize: GlassButtonSize.small,
              semanticLabel: l.addFile,
            ),
          ],
          children: <Widget>[
            if (files.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 40, 16, 16),
                child: Column(
                  children: <Widget>[
                    Icon(
                      Icons.folder_open_rounded,
                      size: 44,
                      color: scheme.onSurface.withValues(alpha: 0.25),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      l.emptyWorkspace,
                      style: appText(
                        size: 16,
                        weight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l.emptyWorkspaceBody,
                      textAlign: TextAlign.center,
                      style: appText(
                        size: 13,
                        color: scheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                    const SizedBox(height: 22),
                    PillButton(
                      label: l.addFile,
                      icon: Icons.add_rounded,
                      expanded: false,
                      onPressed: () => _add(context),
                    ),
                  ],
                ),
              )
            else
              GlassGroupedSection(
                surfaceStyle: GlassSurfaceStyle.solid,
                children: files.map((File file) {
                  final String name = file.path
                      .split(Platform.pathSeparator)
                      .last;
                  final int bytes = file.statSync().size;
                  return GlassListTile(
                    leading: FileTypeIcon(name: name, size: 22),
                    title: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: appText(
                        size: 14.5,
                        weight: FontWeight.w500,
                        color: scheme.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      '\u2066${_size(bytes)}\u2069',
                      style: appText(
                        size: 12,
                        color: scheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                    trailing: CupertinoChevron(
                      color: scheme.onSurface.withValues(alpha: 0.3),
                    ),
                    onTap: () => _preview(context, file),
                    trailingSwipeActions: <GlassSwipeAction>[
                      GlassSwipeAction(
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: Text(l.delete),
                        isDestructive: true,
                        onTap: () => state.deleteWorkspaceFile(file.path),
                      ),
                    ],
                  );
                }).toList(),
              ),
          ],
        );
      },
    );
  }
}
