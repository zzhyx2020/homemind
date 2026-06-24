// lib/screens/vault/set_master_password_screen.dart
// 首次使用密码箱时设置主密码

import 'package:flutter/material.dart';
import '../../database/auth_service.dart';

class SetMasterPasswordScreen extends StatefulWidget {
  const SetMasterPasswordScreen({super.key});

  @override
  State<SetMasterPasswordScreen> createState() => _SetMasterPasswordScreenState();
}

class _SetMasterPasswordScreenState extends State<SetMasterPasswordScreen> {
  final _pw1Controller = TextEditingController();
  final _pw2Controller = TextEditingController();
  final _auth          = AuthService();

  bool _show1 = false;
  bool _show2 = false;
  String? _error;

  @override
  void dispose() {
    _pw1Controller.dispose();
    _pw2Controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final pw1 = _pw1Controller.text;
    final pw2 = _pw2Controller.text;

    if (pw1.length < 6) {
      setState(() => _error = '密码至少6位');
      return;
    }
    if (pw1 != pw2) {
      setState(() => _error = '两次密码不一致');
      return;
    }

    await _auth.setMasterPassword(pw1);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: const Color(0xFF1a1a2e),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.lock_outline, size: 64, color: Color(0xFF9F9CF5)),
                const SizedBox(height: 24),
                const Text(
                  '设置主密码',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '用于解锁密码保险箱\n请牢记此密码，忘记后无法找回',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.5),
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 40),

                // 输入密码
                TextField(
                  controller: _pw1Controller,
                  obscureText: !_show1,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: '主密码（至少6位）',
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
                    fillColor: Colors.white.withOpacity(0.1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _show1 ? Icons.visibility_off : Icons.visibility,
                        color: Colors.white54,
                      ),
                      onPressed: () => setState(() => _show1 = !_show1),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // 确认密码
                TextField(
                  controller: _pw2Controller,
                  obscureText: !_show2,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: '再次输入主密码',
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
                    fillColor: Colors.white.withOpacity(0.1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    errorText: _error,
                    errorStyle: const TextStyle(color: Color(0xFFFF6B6B)),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _show2 ? Icons.visibility_off : Icons.visibility,
                        color: Colors.white54,
                      ),
                      onPressed: () => setState(() => _show2 = !_show2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF534AB7),
                    ),
                    child: const Text('确认设置'),
                  ),
                ),

                const SizedBox(height: 20),
                Text(
                  '⚠️ 此密码仅存储在本设备，忘记后无法恢复',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.orange.withOpacity(0.8),
                    fontSize: 12,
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
