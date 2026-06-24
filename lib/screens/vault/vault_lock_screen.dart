// lib/screens/vault/vault_lock_screen.dart
// 密码保险箱锁屏 - 生物识别 / 主密码验证

import 'package:flutter/material.dart';
import '../../database/auth_service.dart';
import '../../database/app_data_refresh.dart';
import 'vault_screen.dart';
import 'set_master_password_screen.dart';

class VaultLockScreen extends StatefulWidget {
  const VaultLockScreen({super.key});

  @override
  State<VaultLockScreen> createState() => _VaultLockScreenState();
}

class _VaultLockScreenState extends State<VaultLockScreen>
    with WidgetsBindingObserver {
  final _auth          = AuthService();
  final _pwController  = TextEditingController();

  bool _isUnlocked     = false;
  bool _showPassword   = false;
  bool _isLoading      = false;
  String? _errorMsg;
  DateTime? _lockUntil;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppDataRefresh.instance.addListener(_onDataRestored);
    _checkSetup();
  }

  void _onDataRestored() {
    if (mounted) setState(() => _isUnlocked = false);
  }

  @override
  void dispose() {
    AppDataRefresh.instance.removeListener(_onDataRestored);
    WidgetsBinding.instance.removeObserver(this);
    _pwController.dispose();
    super.dispose();
  }

  // 切换到后台再回来时重新锁定
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      setState(() => _isUnlocked = false);
    }
  }

  Future<void> _checkSetup() async {
    final hasPassword = await _auth.hasMasterPasswordSet();
    if (!hasPassword && mounted) {
      // 首次使用：跳转设置主密码
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const SetMasterPasswordScreen()),
      );
      if (result == true) _tryBiometric();
    } else {
      _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    final available = await _auth.isBiometricAvailable();
    if (!available) return;

    setState(() => _isLoading = true);
    final success = await _auth.authenticateWithBiometric();
    if (mounted) {
      setState(() {
        _isLoading = false;
        _isUnlocked = success;
      });
    }
  }

  Future<void> _verifyPassword() async {
    final lockUntil = await _auth.getLockUntil();
    if (lockUntil != null) {
      setState(() => _lockUntil = lockUntil);
      return;
    }

    setState(() { _isLoading = true; _errorMsg = null; });

    final ok = await _auth.verifyMasterPassword(_pwController.text);
    final remaining = await _auth.getRemainingAttempts();

    if (mounted) {
      if (ok) {
        setState(() { _isUnlocked = true; _isLoading = false; });
      } else {
        final until = await _auth.getLockUntil();
        setState(() {
          _isLoading = false;
          _lockUntil = until;
          _errorMsg  = until != null
              ? '连续错误过多，已锁定10分钟'
              : '密码错误，还剩 $remaining 次机会';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isUnlocked) return const VaultScreen();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF1a1a2e),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.shield_outlined, size: 72, color: Color(0xFF9F9CF5)),
                const SizedBox(height: 24),
                const Text(
                  '密码保险箱',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'AES-256 加密保护',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 48),

                // 生物识别按钮
                GestureDetector(
                  onTap: _isLoading ? null : _tryBiometric,
                  child: Container(
                    width: 72, height: 72,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withOpacity(0.2),
                      ),
                    ),
                    child: _isLoading
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(
                            Icons.fingerprint,
                            size: 36,
                            color: Colors.white,
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '指纹 / 面容ID 解锁',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.6),
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(child: Divider(color: Colors.white.withOpacity(0.2))),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '或输入主密码',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.4),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: Colors.white.withOpacity(0.2))),
                  ],
                ),
                const SizedBox(height: 16),

                // 主密码输入框
                TextField(
                  controller: _pwController,
                  obscureText: !_showPassword,
                  enabled: _lockUntil == null,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: '主密码',
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
                    fillColor: Colors.white.withOpacity(0.1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showPassword ? Icons.visibility_off : Icons.visibility,
                        color: Colors.white54,
                      ),
                      onPressed: () => setState(() => _showPassword = !_showPassword),
                    ),
                    errorText: _errorMsg,
                    errorStyle: const TextStyle(color: Color(0xFFFF6B6B)),
                  ),
                  onSubmitted: (_) => _verifyPassword(),
                ),

                if (_lockUntil != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    '锁定中，请稍后再试',
                    style: TextStyle(color: Colors.red.shade300, fontSize: 13),
                  ),
                ],

                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _lockUntil == null ? _verifyPassword : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF534AB7),
                    ),
                    child: const Text('解锁'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
