import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class FileStorage {
  static Future<String> copyToAppDir(String sourcePath, String subdir) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/$subdir');
    if (!await dir.exists()) await dir.create(recursive: true);
    final ext = p.extension(sourcePath);
    final name = '${DateTime.now().millisecondsSinceEpoch}${ext.isEmpty ? '' : ext}';
    final target = '${dir.path}/$name';
    await File(sourcePath).copy(target);
    return target;
  }

  static bool isPdf(String path) => p.extension(path).toLowerCase() == '.pdf';
}
