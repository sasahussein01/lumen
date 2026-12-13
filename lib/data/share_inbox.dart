import 'package:flutter/services.dart';

/// Pictures shared into Lumen from another app.
///
/// The Android side copies the bytes into the app's own cache and hands over a
/// path; this side holds it until the app is ready to open a chat with it, so a
/// share that arrives before the first frame is not lost.
class ShareInbox {
  ShareInbox._();

  static final ShareInbox instance = ShareInbox._();

  static const MethodChannel _channel = MethodChannel('lumen/share');

  /// Called with the path of a shared picture.
  void Function(String path)? onImage;

  bool _wired = false;

  /// Listens for the handover and asks for anything that arrived while the app
  /// was still starting.
  Future<void> wire() async {
    if (_wired) return;
    _wired = true;
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'sharedImage' && call.arguments is String) {
        onImage?.call(call.arguments as String);
      }
      return null;
    });
    try {
      final String? waiting = await _channel.invokeMethod<String>('take');
      if (waiting != null) onImage?.call(waiting);
    } catch (_) {
      // Not on Android, or nothing waiting: nothing to do.
    }
  }
}
