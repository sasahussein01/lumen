import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/l10n.dart';
import '../state/app_state.dart';

/// Writes every chat into one JSON file through the system save dialog, so the
/// file lands where he keeps his files and survives a reinstall or a new phone.
Future<void> saveBackup(BuildContext context, AppState state) async {
  final L10n l = L10nScope.of(context);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final String stamp = DateTime.now().toIso8601String().substring(0, 10);
  final String name = 'lumen-backup-$stamp.json';
  final Uint8List bytes = Uint8List.fromList(
    utf8.encode(state.buildBackup()),
  );
  try {
    final Uri? saved = await FilePicker.saveFile(
      dialogTitle: l.backupTitle,
      fileName: name,
      mimeType: 'application/json',
      bytes: bytes,
    );
    if (saved == null) return; // the dialog was closed
    messenger.showSnackBar(
      SnackBar(content: Text('${l.backupSaved} · $name')),
    );
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l.backupFailed)));
  }
}

/// Reads a backup back in. The picker hands the bytes over, so this works for
/// a file from Downloads or one that arrived in a chat.
Future<void> restoreBackup(BuildContext context, AppState state) async {
  final L10n l = L10nScope.of(context);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  try {
    final PlatformFile? picked = await FilePicker.pickFile(
      dialogTitle: l.restoreTitle,
      type: FileType.custom,
      allowedExtensions: <String>['json'],
    );
    if (picked == null) return;
    final Uint8List bytes = await picked.readAsBytes();
    final int count = await state.restoreBackup(utf8.decode(bytes));
    if (count < 0) {
      messenger.showSnackBar(SnackBar(content: Text(l.restoreFailed)));
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text('${l.restoreDone} · $count')),
    );
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l.restoreFailed)));
  }
}
