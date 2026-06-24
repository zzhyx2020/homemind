// lib/screens/members/members_screen.dart
// 家庭成员管理页面

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../database/database_helper.dart';
import '../../database/app_data_refresh.dart';
import '../../models/models.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final _db = DatabaseHelper();
  List<Member> _members = [];

  // 关系选项
  static const relations = ['本人', '妻子', '爸爸', '妈妈', '儿子', '女儿', '爷爷', '奶奶', '外公', '外婆', '其他'];

  // 关系对应的颜色和图标
  static const relationColors = {
    '本人': Color(0xFF534AB7),
    '妻子': Color(0xFFD4537E),
    '爸爸': Color(0xFF378ADD),
    '妈妈': Color(0xFFD4537E),
    '儿子': Color(0xFF1D9E75),
    '女儿': Color(0xFFD85A30),
    '爷爷': Color(0xFF5F5E5A),
    '奶奶': Color(0xFFBA7517),
    '外公': Color(0xFF5F5E5A),
    '外婆': Color(0xFFBA7517),
    '其他': Color(0xFF888780),
  };

  static const relationEmojis = {
    '本人': '🧑',
    '妻子': '👩',
    '爸爸': '👨',
    '妈妈': '👩',
    '儿子': '👦',
    '女儿': '👧',
    '爷爷': '👴',
    '奶奶': '👵',
    '外公': '👴',
    '外婆': '👵',
    '其他': '🧑',
  };

  @override
  void initState() {
    super.initState();
    AppDataRefresh.instance.addListener(_onDataRestored);
    _loadMembers();
  }

  @override
  void dispose() {
    AppDataRefresh.instance.removeListener(_onDataRestored);
    super.dispose();
  }

  void _onDataRestored() {
    if (mounted) _loadMembers();
  }

  Future<void> _loadMembers() async {
    final members = await _db.getAllMembers();
    if (mounted) setState(() => _members = members);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('我的家庭'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_outlined, color: Colors.white),
            onPressed: _showAddMemberSheet,
          ),
        ],
      ),
      body: _members.isEmpty ? _buildEmpty() : _buildList(),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🏠', style: TextStyle(fontSize: 64)),
          const SizedBox(height: 16),
          Text(
            '还没有家庭成员',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: _showAddMemberSheet,
            icon: const Icon(Icons.add),
            label: const Text('添加第一位成员'),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _members.length,
      itemBuilder: (context, index) {
        final member = _members[index];
        final color  = relationColors[member.relation] ?? const Color(0xFF888780);
        final emoji  = relationEmojis[member.relation] ?? '🧑';
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              radius: 24,
              backgroundColor: color.withOpacity(0.15),
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
            title: Text(
              member.name,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16),
            ),
            subtitle: Text(
              '${member.relation} · ${member.age}岁 · '
              '${DateFormat('yyyy年M月d日').format(member.birthday)}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                fontSize: 13,
              ),
            ),
            trailing: PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit')   _showEditMemberSheet(member);
                if (value == 'delete') _confirmDelete(member);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit',   child: Text('编辑')),
                PopupMenuItem(value: 'delete', child: Text('删除', style: TextStyle(color: Colors.red))),
              ],
            ),
          ),
        );
      },
    );
  }

  // ──────────────────────────────────
  // 添加/编辑成员底部弹出
  // ──────────────────────────────────

  void _showAddMemberSheet()              => _showMemberSheet(null);
  void _showEditMemberSheet(Member member) => _showMemberSheet(member);

  void _showMemberSheet(Member? existing) {
    final nameController  = TextEditingController(text: existing?.name);
    final notesController = TextEditingController(text: existing?.notes);
    String selectedRelation = existing?.relation ?? '爸爸';
    DateTime selectedBirthday = existing?.birthday ?? DateTime(1990, 1, 1);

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
                existing == null ? '添加成员' : '编辑成员',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 20),

              // 姓名
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: '姓名'),
              ),
              const SizedBox(height: 12),

              // 关系选择
              DropdownButtonFormField<String>(
                value: selectedRelation,
                decoration: const InputDecoration(labelText: '关系'),
                items: relations
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (v) => setSheet(() => selectedRelation = v!),
              ),
              const SizedBox(height: 12),

              // 生日选择
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedBirthday,
                    firstDate: DateTime(1920),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setSheet(() => selectedBirthday = picked);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: '生日'),
                  child: Text(
                    DateFormat('yyyy年M月d日').format(selectedBirthday),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 备注
              TextField(
                controller: notesController,
                decoration: const InputDecoration(labelText: '备注（可选）'),
                maxLines: 2,
              ),
              const SizedBox(height: 20),

              ElevatedButton(
                onPressed: () async {
                  final name = nameController.text.trim();
                  if (name.isEmpty) return;

                  if (existing == null) {
                    await _db.insertMember(Member(
                      name: name,
                      relation: selectedRelation,
                      birthday: selectedBirthday,
                      notes: notesController.text.trim().isEmpty
                          ? null
                          : notesController.text.trim(),
                    ));
                  } else {
                    await _db.updateMember(existing.copyWith(
                      name: name,
                      relation: selectedRelation,
                      birthday: selectedBirthday,
                      notes: notesController.text.trim().isEmpty
                          ? null
                          : notesController.text.trim(),
                    ));
                  }

                  if (ctx.mounted) Navigator.pop(ctx);
                  _loadMembers();
                },
                child: const Text('保存'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Member member) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('删除 ${member.name} 及其所有健康记录？此操作不可撤销。'),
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
      await _db.deleteMember(member.id!);
      _loadMembers();
    }
  }
}
