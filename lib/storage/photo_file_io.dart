import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../utils/logger_utils.dart';
import '../utils/photo_format.dart';
import 'photo_encoder_io.dart';

class PhotoFile {
  PhotoFile._(this._file);

  final File _file;

  static String? _docs;
  static Future<String> _docsDir() async =>
      _docs ??= (await getApplicationDocumentsDirectory()).path;

  /// Знаходить фото за іменем, збереженим у БД.
  static Future<PhotoFile> resolve(String stored) async =>
      PhotoFile._(File(p.join(await _docsDir(), stored)));

  /// Зберігає вибране фото у Documents.
  static Future<PhotoFile> save(XFile picked, String prefix) async {
    var bytes = await picked.readAsBytes();
    // На iOS фото вже стиснув плагін. На Android його помилка закрила б
    // додаток, тому там стискаємо самі.
    if (defaultTargetPlatform == TargetPlatform.android &&
        (isHeic(bytes) || isJpeg(bytes) || isPng(bytes))) {
      try {
        bytes = await reencodePhoto(bytes) ?? bytes;
      } catch (e) {
        logMsg("ADD-ERR", "Не вдалося стиснути фото, лишаємо оригінал: $e");
      }
    }

    final ext = photoExtension(bytes, p.extension(picked.path));
    final name = "${DateTime.now().millisecondsSinceEpoch}_$prefix$ext";
    final photo = await resolve(name);
    try {
      await photo.writeAsBytes(bytes);
    } catch (_) {
      // Не лишаємо обрізаний файл, якщо забракло місця.
      if (await photo.exists()) await photo.delete();
      rethrow;
    }
    return photo;
  }

  /// У Documents фото потрапляє одразу, тому тут робити нічого.
  Future<void> commit() async {}
  Future<void> rollback() async {}

  /// Усі фото у Documents або null, якщо папки ще немає.
  static Future<List<PhotoFile>?> list() async {
    final docs = Directory(await _docsDir());
    if (!await docs.exists()) return null;
    return docs
        .listSync()
        .where((f) => f.path.endsWith(".jpg") || f.path.endsWith(".png"))
        .map((f) => PhotoFile._(File(f.path)))
        .toList();
  }

  String get path => _file.path;

  /// Ім'я для зберігання в БД.
  String get name => p.basename(_file.path);

  /// Змінюється після кожного перезапису фото.
  int get version => _file.lastModifiedSync().millisecondsSinceEpoch;

  bool existsSync() => _file.existsSync();
  Future<bool> exists() => _file.exists();
  Future<int> length() => _file.length();
  Future<Uint8List> readAsBytes() => _file.readAsBytes();
  Future<void> writeAsBytes(List<int> bytes) => _file.writeAsBytes(bytes);
  Future<void> delete() => _file.delete();

  ImageProvider get image => FileImage(_file);
  ImageProvider thumbnail(int width) => image;
}
