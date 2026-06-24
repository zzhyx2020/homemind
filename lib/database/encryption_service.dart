// lib/database/encryption_service.dart
// AES-256 加密/解密服务
// 密钥存储在手机安全芯片中（flutter_secure_storage）

import 'dart:math';
import 'dart:convert';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class EncryptionService {
  static final EncryptionService _instance = EncryptionService._internal();
  factory EncryptionService() => _instance;
  EncryptionService._internal();

  static const _keyName = 'family_app_aes_key';
  static const _ivName  = 'family_app_aes_iv';

  final _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  enc.Key?    _key;
  enc.IV?     _iv;

  // 初始化：首次运行时生成密钥，之后从安全存储读取
  Future<void> init() async {
    String? storedKey = await _storage.read(key: _keyName);
    String? storedIV  = await _storage.read(key: _ivName);

    if (storedKey == null || storedIV == null) {
      // 首次运行：生成随机密钥和IV
      final rng     = Random.secure();
      final keyBytes = List<int>.generate(32, (_) => rng.nextInt(256));
      final ivBytes  = List<int>.generate(16, (_) => rng.nextInt(256));

      storedKey = base64Encode(keyBytes);
      storedIV  = base64Encode(ivBytes);

      await _storage.write(key: _keyName, value: storedKey);
      await _storage.write(key: _ivName,  value: storedIV);
    }

    _key = enc.Key(base64Decode(storedKey));
    _iv  = enc.IV(base64Decode(storedIV));
  }

  // 加密明文密码 → 返回Base64密文
  String encrypt(String plainText) {
    if (_key == null || _iv == null) {
      throw StateError('EncryptionService未初始化，请先调用init()');
    }
    final encrypter = enc.Encrypter(enc.AES(_key!, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encrypt(plainText, iv: _iv!);
    return encrypted.base64;
  }

  // 解密Base64密文 → 返回明文密码
  String decrypt(String encryptedBase64) {
    if (_key == null || _iv == null) {
      throw StateError('EncryptionService未初始化，请先调用init()');
    }
    final encrypter = enc.Encrypter(enc.AES(_key!, mode: enc.AESMode.cbc));
    return encrypter.decrypt64(encryptedBase64, iv: _iv!);
  }

  // 清除密钥（慎用：清除后所有密码将无法解密）
  Future<void> clearKeys() async {
    await _storage.delete(key: _keyName);
    await _storage.delete(key: _ivName);
    _key = null;
    _iv  = null;
  }
}
