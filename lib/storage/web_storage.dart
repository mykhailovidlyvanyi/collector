import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Тонка обгортка над IndexedDB: банкноти та фото в одній базі браузера.
class WebStorage {
  WebStorage._();

  static const banknotes = 'banknotes';
  static const photos = 'photos';

  static Future<web.IDBDatabase>? _db;
  static bool _persistRequested = false;

  static final _changes = StreamController<void>.broadcast();
  static final web.BroadcastChannel? _channel = _openChannel();

  /// Скільки разів перезаписано кожне фото, зокрема в інших вкладках.
  static final Map<String, int> photoVersions = {};

  /// Банкноти або фото змінилися в іншій вкладці.
  static Stream<void> get changes {
    _channel; // відкриваємо канал разом із першою підпискою
    return _changes.stream;
  }

  static web.BroadcastChannel? _openChannel() {
    try {
      final channel = web.BroadcastChannel('collector');
      channel.onmessage = (web.MessageEvent event) {
        final photo = event.data.dartify();
        if (photo is String && photo.isNotEmpty) _bumpVersion(photo);
        _changes.add(null);
      }.toJS;
      return channel;
    } catch (_) {
      return null; // старий браузер: вкладки просто не оновлюються самі
    }
  }

  static void _bumpVersion(String photo) =>
      photoVersions[photo] = (photoVersions[photo] ?? 0) + 1;

  /// Повідомляє всі вкладки, що вміст фото змінився.
  static void photoRewritten(String photo) {
    _bumpVersion(photo);
    _channel?.postMessage(photo.toJS);
  }

  static Future<web.IDBDatabase> _open() {
    return _db ??= _openDatabase().onError((Object e, StackTrace s) {
      _db = null; // дозволяємо повторну спробу
      return Future<web.IDBDatabase>.error(e, s);
    });
  }

  static Future<web.IDBDatabase> _openDatabase() async {
    final request = web.window.indexedDB.open('collector', 1);
    request.onupgradeneeded = (web.Event _) {
      final db = request.result as web.IDBDatabase;
      db.createObjectStore(
        banknotes,
        web.IDBObjectStoreParameters(keyPath: 'id'.toJS, autoIncrement: true),
      );
      db.createObjectStore(photos);
    }.toJS;
    final db = await _result(request) as web.IDBDatabase;
    // Браузер може сам закрити з'єднання, наприклад у фоновій вкладці.
    db.onclose = (web.Event _) {
      _db = null;
    }.toJS;
    return db;
  }

  /// Просить браузер не видаляти колекцію, коли бракує місця. Відповіді не
  /// чекаємо: Firefox показує запит, на який користувач може не відповісти.
  static void _requestPersistence() {
    if (_persistRequested) return;
    _persistRequested = true;
    try {
      web.window.navigator.storage
          .persist()
          .toDart
          .then((_) {}, onError: (_) {});
    } catch (_) {
      // Не всі браузери це підтримують, без цього сховище теж працює.
    }
  }

  static Future<web.IDBTransaction> _transaction(
      String store, String mode) async {
    final db = await _open();
    try {
      return db.transaction(store.toJS, mode);
    } catch (_) {
      // З'єднання вже закрите: відкриваємо нове й пробуємо ще раз.
      _db = null;
      return (await _open()).transaction(store.toJS, mode);
    }
  }

  static StateError _failure(web.DOMException? error, String fallback) {
    // Так Safari повідомляє, що втратив зв'язок зі сховищем.
    if (error?.name == 'UnknownError') _db = null;
    return StateError('IndexedDB: ${error?.message ?? fallback}');
  }

  static Future<JSAny?> _result(web.IDBRequest request) {
    final completer = Completer<JSAny?>();
    request.onsuccess = (web.Event _) {
      completer.complete(request.result);
    }.toJS;
    request.onerror = (web.Event _) {
      completer.completeError(_failure(request.error, "помилка"));
    }.toJS;
    return completer.future;
  }

  static Future<JSAny?> read(
    String store,
    web.IDBRequest Function(web.IDBObjectStore) action,
  ) async {
    final tx = await _transaction(store, 'readonly');
    return _result(action(tx.objectStore(store)));
  }

  /// Завершується лише тоді, коли браузер зафіксував транзакцію.
  static Future<JSAny?> write(
    String store,
    web.IDBRequest Function(web.IDBObjectStore) action,
  ) async {
    final tx = await _transaction(store, 'readwrite');
    final completer = Completer<JSAny?>();
    final request = action(tx.objectStore(store));
    void fail(web.Event _) {
      if (completer.isCompleted) return;
      // Під час onerror помилка є лише в запиті: tx.error з'явиться в onabort.
      final error =
          request.readyState == 'done' ? request.error ?? tx.error : tx.error;
      completer.completeError(_failure(error, "запис скасовано"));
    }

    tx.oncomplete = (web.Event _) {
      completer.complete(request.result);
      _requestPersistence();
      if (store == banknotes) _channel?.postMessage(''.toJS);
    }.toJS;
    tx.onerror = fail.toJS;
    tx.onabort = fail.toJS;
    return completer.future;
  }
}
