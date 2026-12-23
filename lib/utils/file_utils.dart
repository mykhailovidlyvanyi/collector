// ..utils/file_utils.dart

import 'package:path/path.dart' as p;
import '../storage/photo_file.dart';
import 'logger_utils.dart';

class FileUtils {
  /// Видаляє старий файл (коли зображення було оновлено).
  static Future<void> deleteReplacedFile(
      String? oldRelativePath, String newFilePath, String label) async {
    if (oldRelativePath == null) return;
    if (p.basename(newFilePath) == oldRelativePath) return;

    // У браузері навіть перевірка наявності читає сховище й може не вдатися.
    try {
      final file = await PhotoFile.resolve(oldRelativePath);
      if (await file.exists()) {
        await file.delete();
        logMsg("DELETE", "Видалено старе $label фото: ${file.path}");
      } else {
        logMsg("DELETE-SKIP", "Старе $label фото вже відсутнє: ${file.path}");
      }
    } catch (e) {
      logMsg("DELETE-ERR",
          "Не вдалося видалити старе $label фото: $oldRelativePath ($e)");
    }
  }

  /// Видаляє проміжні (неактуальні) файли.
  static Future<void> deleteTemporaryFiles(
      List<PhotoFile> files, PhotoFile keep, String label) async {
    for (final f in files) {
      if (f.path == keep.path) continue;

      try {
        if (await f.exists()) {
          await f.delete();
          logMsg("DELETE", "Видалено проміжне $label фото: ${f.path}");
        } else {
          logMsg("DELETE-SKIP", "Проміжне $label фото вже відсутнє: ${f.path}");
        }
      } catch (e) {
        logMsg("DELETE-ERR",
            "Не вдалося видалити проміжне $label фото: ${f.path} ($e)");
      }
    }
  }

  /// Видаляє тимчасові файли (коли скасували створення/редагування).
  static Future<void> deleteCancelledFiles(List<PhotoFile> files, String label) async {
    for (final f in files) {
      try {
        if (await f.exists()) {
          await f.delete();
          logMsg("CANCEL", "Видалено тимчасове $label фото: ${f.path}");
        }
      } catch (e) {
        logMsg("CANCEL-ERR", "Не вдалося видалити фото: ${f.path} ($e)");
      }
    }
  }

  /// Безпечне видалення у dispose (із логуванням помилок).
  static Future<void> deleteOnDispose(List<PhotoFile> files, String label) async {
    for (final f in files) {
      f.delete().then((_) {
        logMsg("DISPOSE", "Видалено тимчасове $label фото: ${f.path}");
      }).catchError((e) {
        logMsg("DISPOSE-ERR",
            "Не вдалося видалити тимчасове $label фото: ${f.path} ($e)");
      });
    }
  }

  /// Видаляє фото за іменем із БД. Помилки лише записує в лог.
  static Future<void> deleteStoredPhoto(String stored, String label) async {
    if (stored.isEmpty) return;
    try {
      await deleteFileSafe(await PhotoFile.resolve(stored), label: label);
    } catch (e) {
      logMsg("DELETE-ERR", "Не вдалося видалити $label: $stored ($e)");
    }
  }

  /// Універсальне видалення одного файлу (без UI).
  static Future<bool> deleteFileSafe(PhotoFile file, {String label = "file"}) async {
    try {
      if (await file.exists()) {
        await file.delete();
        logMsg("DELETE", "Видалено $label: ${file.path}");
        return true;
      }
      logMsg("DELETE-SKIP", "$label вже відсутній: ${file.path}");
    } catch (e) {
      logMsg("DELETE-ERR", "Не вдалося видалити $label: ${file.path} ($e)");
    }
    return false;
  }
}
