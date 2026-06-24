import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 统一的备份目录（导出与导入默认路径一致）
class BackupPaths {
  static const backupFolderName = 'HomeMind/backup';

  static Future<Directory> getBackupDirectory() async {
    Directory? base;
    if (Platform.isAndroid) {
      base = await getExternalStorageDirectory();
    }
    base ??= await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/$backupFolderName');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<String> displayPath() async {
    final dir = await getBackupDirectory();
    return dir.path;
  }

  /// 列出备份目录中的 .fambak 文件，按修改时间倒序
  static Future<List<File>> listBackupFiles() async {
    final dir = await getBackupDirectory();
    if (!await dir.exists()) return [];
    final files = <File>[];
    await for (final entity in dir.list()) {
      if (entity is File && p.extension(entity.path).toLowerCase() == '.fambak') {
        files.add(entity);
      }
    }
    files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return files;
  }

  /// 删除指定备份文件
  static Future<bool> deleteBackupFile(String path) async {
    final file = File(path);
    if (!await file.exists()) return false;
    await file.delete();
    return true;
  }
}
