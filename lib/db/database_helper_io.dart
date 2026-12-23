import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/banknote.dart';
import '../utils/logger_utils.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  /// Поза браузером колекцію змінює лише сам додаток.
  Stream<void> get externalChanges => const Stream.empty();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB("banknotes.db");
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 4, // ⬅️ нова версія БД
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
    CREATE TABLE banknotes(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      country TEXT,
      denomination INTEGER,
      year INTEGER, -- ⬅️ тепер int і може бути NULL
      description TEXT,
      details TEXT,
      frontImagePath TEXT,
      backImagePath TEXT,
      currencyName TEXT
    )
  ''');
    logMsg("DB", "Створено таблицю banknotes");
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE banknotes ADD COLUMN currencyName TEXT');
      logMsg("DB", "Додано колонку currencyName");
    }

    if (oldVersion < 3) {
      // Міграція для denomination → INTEGER
      await db.execute('''
      CREATE TABLE banknotes_new(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        country TEXT,
        denomination INTEGER,
        year TEXT,
        description TEXT,
        details TEXT,
        frontImagePath TEXT,
        backImagePath TEXT,
        currencyName TEXT
      )
    ''');

      await db.execute('''
      INSERT INTO banknotes_new (id, country, denomination, year, description, details, frontImagePath, backImagePath, currencyName)
      SELECT id,
             country,
             CAST(denomination AS INTEGER),
             year,
             description,
             details,
             frontImagePath,
             backImagePath,
             currencyName
      FROM banknotes
    ''');

      await db.execute('DROP TABLE banknotes');
      await db.execute('ALTER TABLE banknotes_new RENAME TO banknotes');

      logMsg("DB", "Мігрував denomination з TEXT → INTEGER");
    }

    if (oldVersion < 4) {
      // Міграція для year → INTEGER (NULL дозволено)
      await db.execute('''
      CREATE TABLE banknotes_new(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        country TEXT,
        denomination INTEGER,
        year INTEGER, -- nullable
        description TEXT,
        details TEXT,
        frontImagePath TEXT,
        backImagePath TEXT,
        currencyName TEXT
      )
    ''');

      await db.execute('''
      INSERT INTO banknotes_new (id, country, denomination, year, description, details, frontImagePath, backImagePath, currencyName)
      SELECT id,
             country,
             denomination,
             CASE
               WHEN year IS NULL OR TRIM(year) = '' THEN NULL
               ELSE CAST(year AS INTEGER)
             END,
             description,
             details,
             frontImagePath,
             backImagePath,
             currencyName
      FROM banknotes
    ''');

      await db.execute('DROP TABLE banknotes');
      await db.execute('ALTER TABLE banknotes_new RENAME TO banknotes');

      logMsg("DB", "Мігрував year з TEXT → INTEGER (NULL дозволено)");
    }
  }

  Future<int> insertBanknote(Banknote note) async {
    final db = await instance.database;
    final id = await db.insert('banknotes', note.toMap());
    logMsg("DB", "Додано нову банкноту (id=$id)");
    return id;
  }

  Future<int> updateBanknote(Banknote newNote) async {
    final db = await instance.database;
    final count = await db.update(
      'banknotes',
      newNote.toMap(),
      where: 'id = ?',
      whereArgs: [newNote.id],
    );
    logMsg("DB", "Оновлено банкноту (id=${newNote.id}), змінено $count рядків");
    return count;
  }

  Future<int> deleteBanknote(int id) async {
    final db = await instance.database;
    final count = await db.delete(
      'banknotes',
      where: 'id = ?',
      whereArgs: [id],
    );
    logMsg("DB", count > 0
        ? "Видалено банкноту (id=$id)"
        : "Банкноту (id=$id) не знайдено для видалення");
    return count;
  }

  Future<List<Banknote>> getBanknotes({String? orderBy}) async {
    final db = await instance.database;
    final orderClause = orderBy ?? "country ASC";
    final result = await db.query('banknotes', orderBy: orderClause);
    logMsg("DB", "Отримано ${result.length} банкнот(и) (сортування: $orderClause)");
    return result.map((map) => Banknote.fromMap(map)).toList();
  }

  Future<Banknote?> getBanknoteById(int id) async {
    final db = await database;
    final maps = await db.query(
      'banknotes',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      logMsg("DB", "Отримано банкноту (id=$id)");
      return Banknote.fromMap(maps.first);
    } else {
      logMsg("DB", "Банкноту (id=$id) не знайдено");
      return null;
    }
  }
}
