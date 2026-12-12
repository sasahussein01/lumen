import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_settings.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../data/app_lock.dart';
import 'widgets/common.dart';

/// The PIN gate. Warm page, the Lumen mark, four dots and a keypad sized for a
/// thumb; the same page sets a new PIN and checks an existing one.
class LockPage extends StatefulWidget {
  const LockPage({
    super.key,
    required this.lock,
    this.choose = false,
    this.onDone,
    this.onCancel,
  });

  final AppLock lock;

  /// When true this page sets a new PIN instead of checking one.
  final bool choose;
  final VoidCallback? onDone;
  final VoidCallback? onCancel;

  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  String _pin = '';
  String? _error;
  String? _first;

  Future<void> _tap(String digit) async {
    if (_pin.length >= AppLock.pinLength) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += digit;
      _error = null;
    });
    if (_pin.length < AppLock.pinLength) return;
    final String entered = _pin;
    if (widget.choose) {
      if (_first == null) {
        setState(() {
          _first = entered;
          _pin = '';
        });
        return;
      }
      if (_first != entered) {
        setState(() {
          _error = L10nScope.of(context).lockWrong;
          _first = null;
          _pin = '';
        });
        return;
      }
      await widget.lock.setPin(entered);
      if (mounted) widget.onDone?.call();
      return;
    }
    if (widget.lock.check(entered)) {
      HapticFeedback.lightImpact();
      widget.onDone?.call();
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _error = L10nScope.of(context).lockWrong;
        _pin = '';
      });
    }
  }

  void _back() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color bg = dark ? Palette.bg : Palette.bgLight;
    final Color fg = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);

    final String title = widget.choose
        ? (_first == null ? l.lockChoosePin : l.lockEnterPin)
        : l.lockEnterPin;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            const Spacer(flex: 2),
            AppMark(size: 44, accent: accent),
            const SizedBox(height: 22),
            Text(
              title,
              style: appSerif(size: 22, color: fg),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                for (int i = 0; i < AppLock.pinLength; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    margin: const EdgeInsets.symmetric(horizontal: 9),
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length ? accent : Colors.transparent,
                      border: Border.all(
                        color: i < _pin.length
                            ? accent
                            : dim.withValues(alpha: 0.5),
                        width: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 22,
              child: Text(
                _error ?? '',
                style: appText(size: 13.5, color: accent),
              ),
            ),
            const Spacer(),
            _Keypad(onDigit: _tap, onBack: _back, fg: fg, dim: dim),
            const SizedBox(height: 26),
            if (widget.onCancel != null)
              TextButton(
                onPressed: widget.onCancel,
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                  style: appText(size: 14, color: dim),
                ),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({
    required this.onDigit,
    required this.onBack,
    required this.fg,
    required this.dim,
  });

  final void Function(String digit) onDigit;
  final VoidCallback onBack;
  final Color fg;
  final Color dim;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, {VoidCallback? onTap, Widget? child}) {
      return SizedBox(
        width: 84,
        height: 66,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Center(
            child:
                child ??
                Text(label, style: appSerif(size: 30, color: fg, height: 1.0)),
          ),
        ),
      );
    }

    // Digits read left to right on every phone keypad, Arabic included, so the
    // pad is pinned to LTR instead of mirroring with the page.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          children: <Widget>[
            for (final List<String> row in <List<String>>[
              <String>['1', '2', '3'],
              <String>['4', '5', '6'],
              <String>['7', '8', '9'],
            ])
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  for (final String d in row) key(d, onTap: () => onDigit(d)),
                ],
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: <Widget>[
                const SizedBox(width: 84, height: 66),
                key('0', onTap: () => onDigit('0')),
                key(
                  '',
                  onTap: onBack,
                  child: Icon(Icons.backspace_outlined, size: 22, color: dim),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
