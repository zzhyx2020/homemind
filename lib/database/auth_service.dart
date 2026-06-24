// lib/database/auth_service.dart
// 生物识别 + 主密码认证服务

import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final _localAuth = LocalAuthentication();
  final _storage   = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _masterKeyName     = 'vault_master_hash';
  static const _failCountKeyName  = 'vault_fail_count';
  static const _lockUntilKeyName  = 'vault_lock_until';
  static const int _maxFailCount  = 5;
  static const int _lockMinutes   = 10;

  // ──────────────────────────────────
  // 生物识别
  // ──────────────────────────────────

  Future<bool> isBiometricAvailable() async {
    final canCheck = await _localAuth.canCheckBiometrics;
    final isSupported = await _localAuth.isDeviceSupported();
    return canCheck && isSupported;
  }

  Future<bool> authenticateWithBiometric() async {
    try {
      return await _localAuth.authenticate(
        localizedReason: '验证身份以访问密码保险箱',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false, // 允许备用PIN码
        ),
      );
    } catch (_) {
      return false;
    }
  }

  // ──────────────────────────────────
  // 主密码管理
  // ──────────────────────────────────

  bool get hasMasterPassword => true; // 实际检查见下方

  Future<bool> hasMasterPasswordSet() async {
    final hash = await _storage.read(key: _masterKeyName);
    return hash != null;
  }

  Future<void> setMasterPassword(String password) async {
    final hash = _hashPassword(password);
    await _storage.write(key: _masterKeyName, value: hash);
    await _resetFailCount();
  }

  Future<bool> verifyMasterPassword(String password) async {
    // 检查是否被锁定
    if (await _isLocked()) return false;

    final stored = await _storage.read(key: _masterKeyName);
    if (stored == null) return false;

    final correct = stored == _hashPassword(password);
    if (correct) {
      await _resetFailCount();
    } else {
      await _incrementFailCount();
    }
    return correct;
  }

  String _hashPassword(String password) {
    final bytes = utf8.encode(password + 'family_app_salt_2024');
    return sha256.convert(bytes).toString();
  }

  // ──────────────────────────────────
  // 失败锁定逻辑
  // ──────────────────────────────────

  Future<bool> _isLocked() async {
    final lockUntil = await _storage.read(key: _lockUntilKeyName);
    if (lockUntil == null) return false;
    final until = DateTime.parse(lockUntil);
    return DateTime.now().isBefore(until);
  }

  Future<DateTime?> getLockUntil() async {
    final lockUntil = await _storage.read(key: _lockUntilKeyName);
    if (lockUntil == null) return null;
    final until = DateTime.parse(lockUntil);
    if (DateTime.now().isAfter(until)) {
      await _storage.delete(key: _lockUntilKeyName);
      return null;
    }
    return until;
  }

  Future<void> _incrementFailCount() async {
    final countStr = await _storage.read(key: _failCountKeyName) ?? '0';
    final count    = int.parse(countStr) + 1;
    await _storage.write(key: _failCountKeyName, value: count.toString());

    if (count >= _maxFailCount) {
      final until = DateTime.now().add(Duration(minutes: _lockMinutes));
      await _storage.write(key: _lockUntilKeyName, value: until.toIso8601String());
    }
  }

  Future<void> _resetFailCount() async {
    await _storage.delete(key: _failCountKeyName);
    await _storage.delete(key: _lockUntilKeyName);
  }

  Future<int> getRemainingAttempts() async {
    final countStr = await _storage.read(key: _failCountKeyName) ?? '0';
    final count    = int.parse(countStr);
    return (_maxFailCount - count).clamp(0, _maxFailCount);
  }
}
