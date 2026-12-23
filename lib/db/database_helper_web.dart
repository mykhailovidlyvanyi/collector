import 'dart:js_interop';

import '../models/banknote.dart';
import '../storage/web_storage.dart';
import '../utils/logger_utils.dart';

/// Той самий API, що й у версії для SQLite, але поверх IndexedDB.
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();

  DatabaseHelper._init();

  /// Банкноти або фото змінилися в іншій вкладці браузера.
  Stream<void> get externalChanges => WebStorage.changes;

  Future<int> insertBanknote(Banknote note) async {
    final map = note.toMap()..remove('id'); // id призначить браузер
    final key = await WebStorage.write(
        WebStorage.banknotes, (s) => s.add(map.jsify()));
    final id = (key as JSNumber).toDartInt;
    logMsg("DB", "Додано нову банкноту (id=$id)");
    return id;
  }

  Future<int> updateBanknote(Banknote newNote) async {
    if (await getBanknoteById(newNote.id!) == null) return 0;
    await WebStorage.write(
        WebStorage.banknotes, (s) => s.put(newNote.toMap().jsify()));
    logMsg("DB", "Оновлено банкноту (id=${newNote.id})");
    return 1;
  }

  Future<int> deleteBanknote(int id) async {
    if (await getBanknoteById(id) == null) return 0;
    await WebStorage.write(WebStorage.banknotes, (s) => s.delete(id.toJS));
    logMsg("DB", "Видалено банкноту (id=$id)");
    return 1;
  }

  Future<List<Banknote>> getBanknotes({String? orderBy}) async {
    final rows =
        await WebStorage.read(WebStorage.banknotes, (s) => s.getAll());
    final maps = (rows as JSArray).toDart.map(_toMap).toList();
    _sort(maps, orderBy ?? "country ASC");
    logMsg("DB", "Отримано ${maps.length} банкнот(и)");
    return maps.map(Banknote.fromMap).toList();
  }

  Future<Banknote?> getBanknoteById(int id) async {
    final row =
        await WebStorage.read(WebStorage.banknotes, (s) => s.get(id.toJS));
    return row == null ? null : Banknote.fromMap(_toMap(row));
  }

  static Map<String, dynamic> _toMap(JSAny? row) =>
      (row.dartify() as Map).map((key, value) => MapEntry(
            key as String,
            value is num ? value.toInt() : value, // у JS усі числа дробові
          ));

  /// Відтворює ORDER BY із SQLite: порожні значення при ASC ідуть першими.
  static void _sort(List<Map<String, dynamic>> maps, String orderBy) {
    final terms = orderBy.split(',').map((t) => t.trim().split(' ')).toList();
    maps.sort((a, b) {
      for (final term in terms) {
        final x = a[term.first] as Comparable?;
        final y = b[term.first] as Comparable?;
        final order = x == null
            ? (y == null ? 0 : -1)
            : (y == null ? 1 : x.compareTo(y));
        if (order != 0) return term.last == 'DESC' ? -order : order;
      }
      return (a['id'] as int).compareTo(b['id'] as int);
    });
  }
}
