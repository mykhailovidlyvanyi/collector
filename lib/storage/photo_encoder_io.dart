import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../utils/photo_format.dart';

/// Зменшує фото до [maxPhotoSide] і стискає: PNG лишається PNG, решта стає
/// JPEG. Кидає виняток, якщо фото не вдалося прочитати.
///
/// Повертає null, якщо вигоди немає і краще лишити оригінал.
Future<Uint8List?> reencodePhoto(Uint8List bytes) async {
  var resized = false;
  // Рушій зменшує фото вже під час декодування, тому навіть знімок на сотні
  // мегапікселів не розгортається в пам'яті повністю.
  final codec = await ui.instantiateImageCodecWithSize(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    getTargetSize: (width, height) {
      final scale = maxPhotoSide / max(width, height);
      if (scale >= 1) return const ui.TargetImageSize();
      resized = true;
      return ui.TargetImageSize(
        width: max(1, (width * scale).round()),
        height: max(1, (height * scale).round()),
      );
    },
  );

  final Uint8List encoded;
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final png = isPng(bytes);
      final data = await image.toByteData(
          format: png ? ui.ImageByteFormat.png : ui.ImageByteFormat.rawRgba);
      final raw = data!.buffer.asUint8List();
      encoded = png
          ? raw
          : await compute(
              _encodeJpeg, (width: image.width, height: image.height, rgba: raw));
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }

  // HEIC перетворюємо завжди: його відкривають не всі браузери.
  final keepOriginal =
      !resized && !isHeic(bytes) && encoded.length >= bytes.length;
  return keepOriginal ? null : encoded;
}

Uint8List _encodeJpeg(({int width, int height, Uint8List rgba}) photo) =>
    img.encodeJpg(
      img.Image.fromBytes(
        width: photo.width,
        height: photo.height,
        bytes: photo.rgba.buffer,
        numChannels: 4,
      ),
      quality: photoQuality,
    );
