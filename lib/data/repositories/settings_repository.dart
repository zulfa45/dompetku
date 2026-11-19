import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/crypto_utils.dart';

class SettingsRepository {
  final SharedPreferences _prefs;
  final FlutterSecureStorage _secureStorage;

  static const String _keyHideBalance = 'hide_balance';
  static const String _keyIsLockEnabled = 'is_lock_enabled';
  static const String _keyUseBiometrics = 'use_biometrics';
  static const String _secureKeyPinHash = 'user_pin_hash';

  SettingsRepository(this._prefs, this._secureStorage);

  bool getHideBalance() {
    return _prefs.getBool(_keyHideBalance) ?? false;
  }

  Future<bool> setHideBalance(bool value) {
    return _prefs.setBool(_keyHideBalance, value);
  }

  bool isLockEnabled() {
    return _prefs.getBool(_keyIsLockEnabled) ?? false;
  }

  Future<bool> setLockEnabled(bool value) {
    return _prefs.setBool(_keyIsLockEnabled, value);
  }

  bool isBiometricEnabled() {
    return _prefs.getBool(_keyUseBiometrics) ?? false;
  }

  Future<bool> setBiometricEnabled(bool value) {
    return _prefs.setBool(_keyUseBiometrics, value);
  }

  Future<String?> getPinHash() {
    return _secureStorage.read(key: _secureKeyPinHash);
  }

  Future<void> setPin(String pin) async {
    final hash = CryptoUtils.hashPin(pin);
    await _secureStorage.write(key: _secureKeyPinHash, value: hash);
  }

  Future<bool> verifyPin(String pin) async {
    final storedHash = await getPinHash();
    if (storedHash == null) return false;
    return CryptoUtils.verifyPin(pin, storedHash);
  }

  Future<void> removePin() async {
    await _secureStorage.delete(key: _secureKeyPinHash);
  }
}
