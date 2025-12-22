// ..utils/file_utils.dart

import 'dart:io';
import 'package:path/path.dart' as p;
import 'image_utils.dart';
import 'logger_utils.dart';

class FileUtils {
  /// Видаляє старий файл (коли зображення було оновлено).
  static Future<void> deleteReplacedFile(
      String? oldRelativePath, String newFilePath, String label) async {
    if (oldRelativePath == null) return;
    if (p.basename(newFilePath) == oldRelativePath) return;

    final oldFullPath = await AppPaths.resolveImagePath(oldRelativePath);
    final file = File(oldFullPath);

    if (await file.exists()) {
      try {
        await file.delete();
        logMsg("DELETE", "Видалено старе $label фото: $oldFullPath");
      } catch (e) {
        logMsg("DELETE-ERR",
            "Не вдалося видалити старе $label фото: $oldFullPath ($e)");
      }
    } else {
      logMsg("DELETE-SKIP", "Старе $label фото вже відсутнє: $oldFullPath");
    }
  }

  /// Видаляє проміжні (неактуальні) файли.
  static Future<void> deleteTemporaryFiles(
      List<File> files, File keep, String label) async {
    for (final f in files) {
      if (f.path == keep.path) continue;

      if (await f.exists()) {
        try {
          await f.delete();
          logMsg("DELETE", "Видалено проміжне $label фото: ${f.path}");
        } catch (e) {
          logMsg("DELETE-ERR",
              "Не вдалося видалити проміжне $label фото: ${f.path} ($e)");
        }
      } else {
        logMsg("DELETE-SKIP", "Проміжне $label фото вже відсутнє: ${f.path}");
      }
    }
  }

  /// Видаляє тимчасові файли (коли скасували створення/редагування).
  static Future<void> deleteCancelledFiles(List<File> files, String label) async {
    for (final f in files) {
      if (await f.exists()) {
        try {
          await f.delete();
          logMsg("CANCEL", "Видалено тимчасове $label фото: ${f.path}");
        } catch (e) {
          logMsg("CANCEL-ERR", "Не вдалося видалити фото: ${f.path} ($e)");
        }
      }
    }
  }

  /// Безпечне видалення у dispose (із логуванням помилок).
  static Future<void> deleteOnDispose(List<File> files, String label) async {
    for (final f in files) {
      f.delete().then((_) {
        logMsg("DISPOSE", "Видалено тимчасове $label фото: ${f.path}");
      }).catchError((e) {
        logMsg("DISPOSE-ERR",
            "Не вдалося видалити тимчасове $label фото: ${f.path} ($e)");
      });
    }
  }

  /// Універсальне видалення одного файлу (без UI).
  static Future<bool> deleteFileSafe(File file, {String label = "file"}) async {
    if (await file.exists()) {
      try {
        await file.delete();
        logMsg("DELETE", "Видалено $label: ${file.path}");
        return true;
      } catch (e) {
        logMsg("DELETE-ERR", "Не вдалося видалити $label: ${file.path} ($e)");
        return false;
      }
    } else {
      logMsg("DELETE-SKIP", "$label вже відсутній: ${file.path}");
      return false;
    }
  }
}
