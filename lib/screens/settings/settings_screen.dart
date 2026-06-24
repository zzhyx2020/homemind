import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import '../../database/backup_paths.dart';
import '../../database/backup_service.dart';
import '../../database/app_data_refresh.dart';
import '../../database/auth_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _backupPath = '加载中...';

  @override
  void initState() {
    super.initState();
    _loadBackupPath();
  }

  Future<void> _loadBackupPath() async {
    final path = await BackupPaths.displayPath();
    if (mounted) setState(() => _backupPath = path);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _sectionTitle(context, '数据备份'),
        _buildCard(context, [
          _tile(context, icon: Icons.backup_outlined, iconColor: const Color(0xFF1D9E75),
            title: '导出备份', subtitle: '加密备份到下方目录',
            onTap: () => _exportBackup(context)),
          const Divider(height: 1, indent: 56),
          _tile(context, icon: Icons.restore_outlined, iconColor: const Color(0xFF378ADD),
            title: '导入恢复', subtitle: '用备份文件替换当前全部数据',
            onTap: () => _importBackup(context)),
          const Divider(height: 1, indent: 56),
          _tile(context, icon: Icons.folder_delete_outlined, iconColor: const Color(0xFFD4537E),
            title: '管理备份文件', subtitle: '查看并删除备份目录中的备份',
            onTap: () => _manageBackupFiles(context)),
        ]),

        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.folder_outlined, size: 16,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.45)),
            const SizedBox(width: 6),
            Expanded(child: Text('备份目录：$_backupPath',
                style: TextStyle(fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55), height: 1.5))),
            IconButton(
              icon: const Icon(Icons.copy, size: 18),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _backupPath));
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('路径已复制')));
              },
            ),
          ]),
        ),

        const SizedBox(height: 20),
        _sectionTitle(context, '安全'),
        _buildCard(context, [
          _tile(context, icon: Icons.lock_reset_outlined, iconColor: const Color(0xFF534AB7),
            title: '修改密码箱主密码', subtitle: '修改密码保险箱的解锁密码',
            onTap: () => _changeMasterPassword(context)),
        ]),

        const SizedBox(height: 20),
        _sectionTitle(context, '关于'),
        _buildCard(context, [
          _tile(context, icon: Icons.info_outline, iconColor: const Color(0xFF888780),
            title: 'HomeMind', subtitle: '版本 1.0.0 · 数据本地存储，保护隐私',
            onTap: () {}),
        ]),

        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            '⚠️ 数据仅存储在本设备。换手机前请导出备份文件（保存在上方备份目录），并记住备份密码。',
            style: TextStyle(fontSize: 12,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), height: 1.6),
          ),
        ),
      ]),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
  );

  Widget _buildCard(BuildContext context, List<Widget> children) =>
      Card(margin: const EdgeInsets.only(bottom: 4), child: Column(children: children));

  Widget _tile(BuildContext context, {required IconData icon, required Color iconColor,
      required String title, required String subtitle, required VoidCallback onTap}) =>
      ListTile(
        leading: Container(width: 36, height: 36,
          decoration: BoxDecoration(color: iconColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, color: iconColor, size: 20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 12,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );

  Future<void> _exportBackup(BuildContext context) async {
    final pwCtrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('设置备份密码'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('备份文件将用此密码加密，导入时需要输入相同密码。', style: TextStyle(fontSize: 13)),
        const SizedBox(height: 12),
        TextField(controller: pwCtrl, obscureText: true,
            decoration: const InputDecoration(labelText: '备份密码（至少6位）')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('开始导出')),
      ],
    ));
    if (ok != true || pwCtrl.text.length < 6) return;
    if (!context.mounted) return;

    showDialog(context: context, barrierDismissible: false,
        builder: (_) => const AlertDialog(content: Row(children: [
          CircularProgressIndicator(), SizedBox(width: 16), Text('正在导出...')
        ])));

    try {
      final path = await BackupService().exportBackup(backupPassword: pwCtrl.text);
      await _loadBackupPath();
      if (!context.mounted) return;
      Navigator.pop(context);
      showDialog(context: context, builder: (ctx) => AlertDialog(
        title: const Text('导出成功'),
        content: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('备份文件已保存到：', style: TextStyle(fontSize: 13)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Theme.of(ctx).dividerColor)),
            child: Row(children: [
              Expanded(child: Text(path, style: const TextStyle(fontSize: 12))),
              IconButton(icon: const Icon(Icons.copy, size: 18),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: path));
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('路径已复制')));
                  }),
            ]),
          ),
          const SizedBox(height: 8),
          const Text('请妥善保管备份文件和备份密码', style: TextStyle(fontSize: 12, color: Colors.orange)),
        ]),
        actions: [ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('确认'))],
      ));
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('导出失败：$e')));
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    final proceed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('导入备份'),
      content: const Text('导入将清空当前所有数据，并用备份文件中的内容完全替换。\n\n此操作不可撤销，确认继续？'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('继续')),
      ],
    ));
    if (proceed != true || !context.mounted) return;

    final filePath = await _pickBackupFile(context);
    if (filePath == null || !context.mounted) return;
    final fileName = p.basename(filePath);

    final pwCtrl = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('输入备份密码'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('文件：$fileName',
            style: const TextStyle(fontSize: 12), maxLines: 2, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 12),
        TextField(controller: pwCtrl, obscureText: true,
            decoration: const InputDecoration(labelText: '备份密码')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('导入')),
      ],
    ));
    if (ok != true || !context.mounted) return;

    showDialog(context: context, barrierDismissible: false,
        builder: (_) => const AlertDialog(content: Row(children: [
          CircularProgressIndicator(), SizedBox(width: 16), Text('正在导入...')
        ])));

    try {
      final stats = await BackupService().importBackup(
          filePath: filePath, backupPassword: pwCtrl.text);
      if (!context.mounted) return;
      Navigator.pop(context);
      AppDataRefresh.instance.notifyDataRestored();
      showDialog(context: context, builder: (ctx) => AlertDialog(
        title: const Text('导入成功'),
        content: Text('已恢复：\n· 成员 ${stats['members']} 位\n· 健康记录 ${stats['health']} 条\n'
            '· 医疗档案 ${stats['medical'] ?? 0} 份\n· 药物 ${stats['medicines'] ?? 0} 种\n'
            '· 服药记录 ${stats['doseEntries'] ?? 0} 条\n'
            '· 日记 ${stats['diaries']} 篇\n· 密码 ${stats['passwords']} 条'),
        actions: [ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('确认'))],
      ));
    } catch (e) {
      if (!context.mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('导入失败，请检查密码：$e')));
    }
  }

  /// 优先从备份目录选择；Android 系统文件选择器不支持 initialDirectory
  Future<String?> _pickBackupFile(BuildContext context) async {
    const otherLocation = '__other__';
    final backupPath = await BackupPaths.displayPath();
    final backupFiles = await BackupPaths.listBackupFiles();
    if (!context.mounted) return null;

    final selected = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final muted = Theme.of(ctx).colorScheme.onSurface.withOpacity(0.55);
        return AlertDialog(
          title: const Text('选择备份文件'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('备份目录', style: TextStyle(fontSize: 12, color: muted)),
                const SizedBox(height: 4),
                Text(backupPath, style: const TextStyle(fontSize: 11, height: 1.4)),
                const SizedBox(height: 12),
                if (backupFiles.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text('此目录暂无备份文件', style: TextStyle(fontSize: 13, color: muted)),
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(ctx).size.height * 0.35),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: backupFiles.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final file = backupFiles[i];
                        final modified = DateFormat('yyyy-MM-dd HH:mm')
                            .format(file.lastModifiedSync());
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.insert_drive_file_outlined, size: 22),
                          title: Text(p.basename(file.path),
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(modified, style: const TextStyle(fontSize: 11)),
                          onTap: () => Navigator.pop(ctx, file.path),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, otherLocation),
                child: const Text('从其他位置选择')),
          ],
        );
      },
    );
    if (selected == null) return null;
    if (selected != otherLocation) return selected;

    final backupDir = await BackupPaths.getBackupDirectory();
    final pickResult = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['fambak'],
      initialDirectory: backupDir.path,
      dialogTitle: '选择备份文件 (.fambak)',
    );
    if (pickResult == null || pickResult.files.single.path == null) return null;
    return pickResult.files.single.path!;
  }

  Future<void> _manageBackupFiles(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (ctx) => const _BackupManageDialog(),
    );
  }

  Future<void> _changeMasterPassword(BuildContext context) async {
    final oldCtrl     = TextEditingController();
    final newCtrl     = TextEditingController();
    final confirmCtrl = TextEditingController();
    final auth = AuthService();
    String? error;
    await showDialog(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => AlertDialog(
        title: const Text('修改主密码'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: oldCtrl, obscureText: true,
              decoration: const InputDecoration(labelText: '当前主密码')),
          const SizedBox(height: 12),
          TextField(controller: newCtrl, obscureText: true,
              decoration: const InputDecoration(labelText: '新主密码（至少6位）')),
          const SizedBox(height: 12),
          TextField(controller: confirmCtrl, obscureText: true,
              decoration: InputDecoration(labelText: '确认新密码', errorText: error)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          ElevatedButton(onPressed: () async {
            if (!await auth.verifyMasterPassword(oldCtrl.text)) {
              set(() => error = '当前密码错误'); return;
            }
            if (newCtrl.text.length < 6) { set(() => error = '至少6位'); return; }
            if (newCtrl.text != confirmCtrl.text) { set(() => error = '两次不一致'); return; }
            await auth.setMasterPassword(newCtrl.text);
            if (ctx.mounted) {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('主密码已修改')));
            }
          }, child: const Text('确认修改')),
        ],
      ),
    ));
  }
}

class _BackupManageDialog extends StatefulWidget {
  const _BackupManageDialog();

  @override
  State<_BackupManageDialog> createState() => _BackupManageDialogState();
}

class _BackupManageDialogState extends State<_BackupManageDialog> {
  List<File> _files = [];
  String _backupPath = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final path = await BackupPaths.displayPath();
    final files = await BackupPaths.listBackupFiles();
    if (mounted) {
      setState(() {
        _backupPath = path;
        _files = files;
        _loading = false;
      });
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _confirmDelete(File file) async {
    final name = p.basename(file.path);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除备份'),
        content: Text('确定删除备份文件「$name」？\n\n删除后无法恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final deleted = await BackupPaths.deleteBackupFile(file.path);
    if (!mounted) return;
    if (deleted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('已删除 $name')));
      await _load();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('删除失败，文件可能已不存在')));
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurface.withOpacity(0.55);
    return AlertDialog(
      title: const Text('管理备份文件'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('备份目录', style: TextStyle(fontSize: 12, color: muted)),
            const SizedBox(height: 4),
            Text(_backupPath, style: const TextStyle(fontSize: 11, height: 1.4)),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_files.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('此目录暂无备份文件', style: TextStyle(fontSize: 13, color: muted)),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.4),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _files.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final file = _files[i];
                    final modified =
                        DateFormat('yyyy-MM-dd HH:mm').format(file.lastModifiedSync());
                    final size = _formatSize(file.lengthSync());
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.insert_drive_file_outlined, size: 22),
                      title: Text(p.basename(file.path),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('$modified · $size',
                          style: const TextStyle(fontSize: 11)),
                      trailing: IconButton(
                        icon: Icon(Icons.delete_outline,
                            color: Theme.of(context).colorScheme.error, size: 22),
                        tooltip: '删除',
                        onPressed: () => _confirmDelete(file),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('关闭')),
      ],
    );
  }
}
