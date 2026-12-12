import 'package:flutter/material.dart';

import '../data/app_lock.dart';
import 'lock_page.dart';

/// Holds the app behind its PIN when the lock is on. It checks once on start
/// and again whenever the app comes back from the background, which is the
/// moment a phone left on a table would otherwise show everything.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  AppLock? _lock;
  bool _unlocked = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    final AppLock lock = await AppLock.load();
    if (!mounted) return;
    setState(() {
      _lock = lock;
      _unlocked = !lock.enabled;
      _ready = true;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && (_lock?.enabled ?? false)) {
      setState(() => _unlocked = false);
    }
  }

  /// Called by the settings page after the PIN is set or removed, so the gate
  /// does not keep the user out of the app he just unlocked.
  @override
  Widget build(BuildContext context) {
    if (!_ready) return widget.child;
    final AppLock? lock = _lock;
    if (lock == null || !lock.enabled || _unlocked) return widget.child;
    return LockPage(
      lock: lock,
      onDone: () => setState(() => _unlocked = true),
    );
  }
}

/// Opens the settings row for the lock: turn it on by choosing a PIN, or turn
/// it off after typing the current one.
Future<void> openLockSettings(BuildContext context) async {
  final AppLock lock = await AppLock.load();
  if (!context.mounted) return;
  if (!lock.enabled) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => LockPage(
          lock: lock,
          choose: true,
          onDone: () => Navigator.of(context).pop(),
          onCancel: () => Navigator.of(context).pop(),
        ),
      ),
    );
    return;
  }
  Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (BuildContext context) => LockPage(
        lock: lock,
        onDone: () async {
          await lock.disable();
          if (context.mounted) Navigator.of(context).pop();
        },
        onCancel: () => Navigator.of(context).pop(),
      ),
    ),
  );
}
