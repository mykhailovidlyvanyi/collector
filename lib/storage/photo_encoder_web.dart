import 'dart:async';
import 'dart:js_interop';
import 'dart:math';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../utils/photo_format.dart';

/// Перемальовує фото через canvas, зменшуючи до [maxPhotoSide].
///
/// Повертає null, якщо браузер не вміє прочитати фото або закодувати його
/// у [mimeType].
Future<Uint8List?> reencodePhoto(Uint8List bytes, String mimeType) async {
  final url = web.URL.createObjectURL(web.Blob([bytes.toJS].toJS));
  final canvas = web.HTMLCanvasElement();
  try {
    final image = web.HTMLImageElement()..src = url;
    await image.decode().toDart;

    final width = image.naturalWidth, height = image.naturalHeight;
    if (width == 0 || height == 0) return null;
    final scale = min(1.0, maxPhotoSide / max(width, height));
    canvas
      ..width = max(1, (width * scale).round())
      ..height = max(1, (height * scale).round());
    (canvas.getContext('2d') as web.CanvasRenderingContext2D)
      ..imageSmoothingQuality = 'high'
      ..drawImage(image, 0, 0, canvas.width, canvas.height);

    final done = Completer<web.Blob?>();
    canvas.toBlob(((web.Blob? blob) => done.complete(blob)).toJS, mimeType,
        (photoQuality / 100).toJS);
    final blob = await done.future;
    // Замість непідтримуваного формату браузер мовчки віддає PNG.
    if (blob == null || blob.type != mimeType) return null;
    return (await blob.arrayBuffer().toDart).toDart.asUint8List();
  } catch (_) {
    return null;
  } finally {
    web.URL.revokeObjectURL(url);
    // Safari довго тримає пам'ять canvas, якщо не звільнити її явно.
    canvas
      ..width = 0
      ..height = 0;
  }
}
