import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// The Android side of the bridge: a foreground service so the socket keeps
/// answering while the app is in the background, and a way for the
/// notification's stop button to close the link from outside the app.
///
/// On any other platform, or in a test, every call here is a no-op: the bridge
/// still works while the app is in front, and nothing pretends otherwise.
class TerminalServiceHost {
  TerminalServiceHost._();

  static const MethodChannel _channel = MethodChannel('lumen/terminal');

  static Future<void> Function()? onStopFromNotification;

  static bool _hooked = false;

  static bool get supported => Platform.isAndroid;

  static void _hook() {
    if (_hooked) return;
    _hooked = true;
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'stopFromNotification') {
        await onStopFromNotification?.call();
      }
      return null;
    });
  }

  static Future<void> start() async {
    if (!supported) return;
    _hook();
    try {
      await _channel.invokeMethod<void>('start');
    } catch (_) {
      // No service means the app runs the bridge only while it is open.
    }
  }

  static Future<void> stop() async {
    if (!supported) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }
}
