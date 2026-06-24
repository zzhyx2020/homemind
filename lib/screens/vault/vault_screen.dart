// lib/screens/vault/vault_screen.dart
// 密码保险箱主界面 - 列表、搜索、增删

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../database/encryption_service.dart';
import '../../models/models.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  final _db         = DatabaseHelper();
  final _crypto     = EncryptionService();

  List<PasswordEntry> _all       = [];
  List<PasswordEntry> _filtered  = [];
  String _selectedCategory       = '全部';
  final _searchController        = TextEditingController();

  static const categories = ['全部', '银行', '证券', '支付', 'APP', '网站', '其他'];

  static const categoryIcons = {
    '银行': Icons.account_balance_outlined,
    '证券': Icons.trending_up_outlined,
    '支付': Icons.payment_outlined,
    'APP': Icons.apps_outlined,
    '网站': Icons.language_outlined,
    '其他': Icons.key_outlined,
  };

  static const categoryColors = {
    '银行': Color(0xFF185FA5),
    '证券': Color(0xFF0F6E56),
    '支付': Color(0xFF993556),
    'APP': Color(0xFF534AB7),
    '网站': Color(0xFF854F0B),
    '其他': Color(0xFF5F5E5A),
  };

  @override
  void initState() {
    super.initState();
    _loadPasswords();
    _searchController.addListener(_applyFilter);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPasswords() async {
    final list = await _db.getAllPasswords();
    if (mounted) {
      setState(() {
        _all = list;
        _applyFilter();
      });
    }
  }

  void _applyFilter() {
    final keyword = _searchController.text.toLowerCase();
    setState(() {
      _filtered = _all.where((e) {
        final catMatch = _selectedCategory == '全部' || e.category == _selectedCategory;
        final kwMatch  = keyword.isEmpty ||
            e.title.toLowerCase().contains(keyword) ||
            e.username.toLowerCase().contains(keyword);
        return catMatch && kwMatch;
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('密码保险箱'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline, size: 14, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    'AES-256',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // 搜索框
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                hintText: '搜索账号名称...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),

          // 分类筛选
          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: categories.length,
              itemBuilder: (_, i) {
                final cat      = categories[i];
                final selected = cat == _selectedCategory;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _selectedCategory = cat);
                      _applyFilter();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF534AB7)
                            : Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF534AB7)
                              : Theme.of(context).dividerColor,
                        ),
                      ),
                      child: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 13,
                          color: selected
                              ? Colors.white
                              : Theme.of(context).colorScheme.onSurface,
                          fontWeight: selected ? FontWeight.w500 : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // 列表
          Expanded(
            child: _filtered.isEmpty
                ? Center(
                    child: Text(
                      _all.isEmpty ? '点击右下角 + 添加第一条密码' : '没有匹配的记录',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                    itemCount: _filtered.length,
                    itemBuilder: (_, i) => _buildPasswordCard(_filtered[i]),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showEditSheet(null),
        backgroundColor: const Color(0xFF534AB7),
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildPasswordCard(PasswordEntry entry) {
    final color = categoryColors[entry.category] ?? const Color(0xFF5F5E5A);
    final icon  = categoryIcons[entry.category] ?? Icons.key_outlined;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          width: 44, height: 44,
          decoration: BoxDecoration(
            color: color.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        title: Text(
          entry.title,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          entry.username,
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 复制密码按钮
            IconButton(
              icon: const Icon(Icons.copy_outlined, size: 20),
              tooltip: '复制密码',
              onPressed: () => _copyPassword(entry),
            ),
            // 更多操作
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'view')   _showViewSheet(entry);
                if (value == 'edit')   _showEditSheet(entry);
                if (value == 'delete') _confirmDelete(entry);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'view',   child: Text('查看密码')),
                PopupMenuItem(value: 'edit',   child: Text('编辑')),
                PopupMenuItem(value: 'delete', child: Text('删除', style: TextStyle(color: Colors.red))),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────
  // 查看密码（带遮盖）
  // ──────────────────────────────────

  void _showViewSheet(PasswordEntry entry) {
    bool visible = false;
    String plainPw = '';
    try {
      plainPw = _crypto.decrypt(entry.encryptedPassword);
    } catch (_) {
      plainPw = '解密失败';
    }

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(entry.title,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(entry.category,
                  style: TextStyle(
                    color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.5),
                    fontSize: 13,
                  )),
              const SizedBox(height: 20),
              _infoRow('账号', entry.username, copyable: true),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _infoRow(
                      '密码',
                      visible ? plainPw : '••••••••',
                      copyable: visible,
                    ),
                  ),
                  IconButton(
                    icon: Icon(visible ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setSheet(() => visible = !visible),
                  ),
                ],
              ),
              if (entry.notes != null && entry.notes!.isNotEmpty) ...[
                const SizedBox(height: 12),
                _infoRow('备注', entry.notes!),
              ],
              const SizedBox(height: 8),
              Text(
                '最后更新：${DateFormat('yyyy年M月d日').format(entry.updatedAt)}',
                style: TextStyle(
                  color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.4),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool copyable = false}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    )),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontSize: 15)),
              ],
            ),
          ),
          if (copyable)
            GestureDetector(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('已复制'), duration: Duration(seconds: 1)),
                );
              },
              child: const Icon(Icons.copy_outlined, size: 18),
            ),
        ],
      ),
    );
  }

  // ──────────────────────────────────
  // 复制密码到剪贴板
  // ──────────────────────────────────

  void _copyPassword(PasswordEntry entry) {
    try {
      final plain = _crypto.decrypt(entry.encryptedPassword);
      Clipboard.setData(ClipboardData(text: plain));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已复制 ${entry.title} 的密码'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('复制失败')),
      );
    }
  }

  // ──────────────────────────────────
  // 添加/编辑密码底部弹出
  // ──────────────────────────────────

  void _showEditSheet(PasswordEntry? existing) {
    final titleController    = TextEditingController(text: existing?.title);
    final usernameController = TextEditingController(text: existing?.username);
    final notesController    = TextEditingController(text: existing?.notes);
    final pwController       = TextEditingController();
    bool showPw              = false;

    String category = existing?.category ?? '其他';

    // 如果是编辑模式，解密填入密码
    if (existing != null) {
      try {
        pwController.text = _crypto.decrypt(existing.encryptedPassword);
      } catch (_) {}
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                existing == null ? '添加密码' : '编辑密码',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 20),

              // 分类
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(labelText: '分类'),
                items: ['银行', '证券', '支付', 'APP', '网站', '其他']
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setSheet(() => category = v!),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: titleController,
                decoration: const InputDecoration(labelText: '名称（如：工商银行）'),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: usernameController,
                decoration: const InputDecoration(labelText: '账号 / 用户名'),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: pwController,
                obscureText: !showPw,
                decoration: InputDecoration(
                  labelText: '密码',
                  suffixIcon: IconButton(
                    icon: Icon(showPw ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setSheet(() => showPw = !showPw),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: '备注（可选，如：网银密码、取款密码）',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 20),

              ElevatedButton(
                onPressed: () async {
                  final title    = titleController.text.trim();
                  final username = usernameController.text.trim();
                  final pw       = pwController.text;

                  if (title.isEmpty || username.isEmpty || pw.isEmpty) return;

                  final encrypted = _crypto.encrypt(pw);

                  if (existing == null) {
                    await _db.insertPassword(PasswordEntry(
                      category:          category,
                      title:             title,
                      username:          username,
                      encryptedPassword: encrypted,
                      notes:             notesController.text.trim().isEmpty
                          ? null
                          : notesController.text.trim(),
                      updatedAt: DateTime.now(),
                    ));
                  } else {
                    await _db.updatePassword(existing.copyWith(
                      category:          category,
                      title:             title,
                      username:          username,
                      encryptedPassword: encrypted,
                      notes:             notesController.text.trim().isEmpty
                          ? null
                          : notesController.text.trim(),
                      updatedAt: DateTime.now(),
                    ));
                  }

                  if (ctx.mounted) Navigator.pop(ctx);
                  _loadPasswords();
                },
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(PasswordEntry entry) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('删除 ${entry.title} 的密码记录？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _db.deletePassword(entry.id!);
      _loadPasswords();
    }
  }
}
