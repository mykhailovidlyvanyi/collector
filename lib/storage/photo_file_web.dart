import 'dart:async';
import 'dart:js_interop';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../utils/photo_format.dart';
import 'photo_encoder_web.dart';
import 'unsupported_photo_exception.dart';
import 'web_storage.dart';

class PhotoFile {
  PhotoFile._(this.name, this._exists);

  /// Ключ в IndexedDB, він же ім'я для зберігання в БД.
  final String name;
  bool _exists;

  /// Вибране фото живе в пам'яті, доки не збережуть банкноту. Інакше після
  /// закриття вкладки воно назавжди лишилося б у сховищі.
  Uint8List? _picked;
  bool _committed = false;

  static Future<PhotoFile> resolve(String stored) async {
    final count =
        await WebStorage.read(WebStorage.photos, (s) => s.count(stored.toJS));
    return PhotoFile._(stored, (count as JSNumber).toDartInt > 0);
  }

  static Future<PhotoFile> save(XFile picked, String prefix) async {
    var bytes = await picked.readAsBytes();

    if (isHeic(bytes)) {
      // HEIC показує лише Safari, тому зберігаємо JPEG, який відкриється всюди.
      final jpeg = await reencodePhoto(bytes, 'image/jpeg');
      if (jpeg == null) throw UnsupportedPhotoException(picked.name);
      bytes = jpeg;
    } else if (isJpeg(bytes) || isPng(bytes)) {
      final smaller = await reencodePhoto(
          bytes, isJpeg(bytes) ? 'image/jpeg' : 'image/png');
      if (smaller != null && smaller.length < bytes.length) bytes = smaller;
    }
    if (!await _canDecode(bytes)) throw UnsupportedPhotoException(picked.name);

    // У браузері path — це blob-адреса, розширення є лише в імені.
    final ext = photoExtension(bytes, p.extension(picked.name));
    return PhotoFile._(
        "${DateTime.now().millisecondsSinceEpoch}_$prefix$ext", true)
      .._picked = bytes;
  }

  /// Записує щойно вибране фото у сховище.
  Future<void> commit() async {
    final bytes = _picked;
    if (bytes == null || _committed) return;
    await _put(bytes);
    _committed = true;
  }

  /// Скасовує [commit], якщо банкноту зберегти не вдалося.
  Future<void> rollback() async {
    if (_picked == null || !_committed) return;
    await WebStorage.write(WebStorage.photos, (s) => s.delete(name.toJS));
    _committed = false;
  }

  /// Чи вміє браузер показати це фото.
  static Future<bool> _canDecode(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 64);
      final frame = await codec.getNextFrame();
      frame.image.dispose();
      codec.dispose();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<List<PhotoFile>?> list() async {
    final keys =
        await WebStorage.read(WebStorage.photos, (s) => s.getAllKeys());
    return (keys as JSArray)
        .toDart
        .map((k) => PhotoFile._((k as JSString).toDart, true))
        .toList();
  }

  String get path => name;
  int get version => WebStorage.photoVersions[name] ?? 0;

  bool existsSync() => _exists;
  Future<bool> exists() async =>
      _exists = _picked != null || (await resolve(name))._exists;
  Future<int> length() async => (await readAsBytes()).length;

  Future<Uint8List> readAsBytes() async {
    final picked = _picked;
    if (picked != null) return picked;
    final value =
        await WebStorage.read(WebStorage.photos, (s) => s.get(name.toJS));
    if (value == null) throw StateError("Фото не знайдено: $name");
    return (value as JSUint8Array).toDart;
  }

  Future<void> writeAsBytes(List<int> bytes) async {
    await _put(bytes is Uint8List ? bytes : Uint8List.fromList(bytes));
    _picked = null;
    WebStorage.photoRewritten(name);
    _exists = true;
  }

  Future<void> _put(Uint8List bytes) =>
      WebStorage.write(WebStorage.photos, (s) => s.put(bytes.toJS, name.toJS));

  Future<void> delete() async {
    if (_picked == null || _committed) {
      await WebStorage.write(WebStorage.photos, (s) => s.delete(name.toJS));
    }
    _picked = null;
    _committed = false;
    _exists = false;
  }

  ImageProvider get image => _StoredPhotoImage(this, version);

  /// Декодує зменшену копію, щоб список не займав сотні мегабайт у вкладці.
  ImageProvider thumbnail(int width) => ResizeImage(image, width: width);
}

/// Читає фото з IndexedDB лише тоді, коли його треба показати.
@immutable
class _StoredPhotoImage extends ImageProvider<_StoredPhotoImage> {
  const _StoredPhotoImage(this.photo, this.version);

  final PhotoFile photo;
  final int version;

  @override
  Future<_StoredPhotoImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
      _StoredPhotoImage key, ImageDecoderCallback decode) {
    final completer =
        MultiFrameImageStreamCompleter(codec: _load(decode), scale: 1);
    // Невдале завантаження не лишаємо в кеші, щоб наступна спроба спрацювала.
    completer.addEphemeralErrorListener((_, __) {
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
    });
    return completer;
  }

  Future<ui.Codec> _load(ImageDecoderCallback decode) async =>
      decode(await ui.ImmutableBuffer.fromUint8List(await photo.readAsBytes()));

  @override
  bool operator ==(Object other) =>
      other is _StoredPhotoImage &&
      other.photo.name == photo.name &&
      other.version == version;

  @override
  int get hashCode => Object.hash(photo.name, version);
}
