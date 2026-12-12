import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A four-digit PIN for the app itself, stored as a salted hash. The PIN never
/// leaves the device and is never written anywhere in the clear.
class AppLock {
  AppLock._(this._prefs);

  final SharedPreferences _prefs;

  static const String _kEnabled = 'lumen.lock.enabled';
  static const String _kHash = 'lumen.lock.hash';
  static const int pinLength = 4;

  static Future<AppLock> load() async =>
      AppLock._(await SharedPreferences.getInstance());

  bool get enabled => _prefs.getBool(_kEnabled) ?? false;

  Future<void> setPin(String pin) async {
    await _prefs.setString(_kHash, _hash(pin));
    await _prefs.setBool(_kEnabled, true);
  }

  Future<void> disable() async {
    await _prefs.remove(_kHash);
    await _prefs.setBool(_kEnabled, false);
  }

  bool check(String pin) => _prefs.getString(_kHash) == _hash(pin);

  static String _hash(String pin) =>
      sha256.convert(utf8.encode('lumen-lock-v1:$pin')).toString();
}
