// lib/utils/image_utils.dart
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class AppPaths {
  static String? _docs;
  static Future<String> docsDir() async =>
      _docs ??= (await getApplicationDocumentsDirectory()).path;

  /// Складає повний шлях до фото з імені файлу
  static Future<String> resolveImagePath(String stored) async {
    final dir = await docsDir();
    return p.join(dir, stored);
  }

  /// Копіює файл у Documents і повертає лише ІМ'Я (для зберігання в БД)
  static Future<String> saveToDocsReturnName(File imageFile, String prefix) async {
    final dir = await docsDir();
    final ext = p.extension(imageFile.path);
    final fileName = "${DateTime.now().millisecondsSinceEpoch}_$prefix$ext";
    final newPath = p.join(dir, fileName);
    await imageFile.copy(newPath);
    return fileName;
  }
}
