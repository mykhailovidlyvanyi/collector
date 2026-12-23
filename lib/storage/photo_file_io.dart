import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class PhotoFile {
  PhotoFile._(this._file);

  final File _file;

  static String? _docs;
  static Future<String> _docsDir() async =>
      _docs ??= (await getApplicationDocumentsDirectory()).path;

  /// Знаходить фото за іменем, збереженим у БД.
  static Future<PhotoFile> resolve(String stored) async =>
      PhotoFile._(File(p.join(await _docsDir(), stored)));

  /// Копіює вибране фото у Documents.
  static Future<PhotoFile> save(XFile picked, String prefix) async {
    final ext = p.extension(picked.path);
    final name = "${DateTime.now().millisecondsSinceEpoch}_$prefix$ext";
    final photo = await resolve(name);
    await File(picked.path).copy(photo.path);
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
