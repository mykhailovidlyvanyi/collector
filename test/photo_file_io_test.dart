import 'dart:io';

import 'package:collector/storage/photo_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory docs;
  late Directory cache;

  setUpAll(() async {
    docs = await Directory.systemTemp.createTemp('collector_docs');
    cache = await Directory.systemTemp.createTemp('collector_cache');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => docs.path);
  });

  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  tearDownAll(() async {
    await docs.delete(recursive: true);
    await cache.delete(recursive: true);
  });

  Future<PhotoFile> save(String name, List<int> bytes) {
    final source = File('${cache.path}/$name')..writeAsBytesSync(bytes);
    return PhotoFile.save(XFile(source.path), 'front');
  }

  /// Ліва половина червона, права синя.
  img.Image halves(int width, int height) {
    final image = img.Image(width: width, height: height);
    img.fill(image, color: img.ColorRgb8(0, 0, 255));
    return img.fillRect(image,
        x1: 0,
        y1: 0,
        x2: width ~/ 2 - 1,
        y2: height - 1,
        color: img.ColorRgb8(255, 0, 0));
  }

  test('зменшує велике фото до 2500 px', () async {
    final photo =
        await save('big.jpg', img.encodeJpg(halves(4000, 3000), quality: 95));
    final result = img.decodeJpg(await photo.readAsBytes())!;

    expect((result.width, result.height), (2500, 1875));
    expect(result.getPixel(100, 900).r, greaterThan(200));
    expect(result.getPixel(2400, 900).b, greaterThan(200));
  });

  test('враховує поворот з EXIF', () async {
    final source = halves(4000, 3000)..exif.imageIfd.orientation = 6;
    final photo = await save('rotated.jpg', img.encodeJpg(source));
    final result = img.decodeJpg(await photo.readAsBytes())!;

    // Після повороту на 90° за годинниковою ліва половина опиняється вгорі.
    expect((result.width, result.height), (1875, 2500));
    expect(result.getPixel(900, 100).r, greaterThan(200));
    expect(result.getPixel(900, 2400).b, greaterThan(200));
  });

  test('PNG лишається PNG', () async {
    final photo = await save('big.png', img.encodePng(halves(3000, 1000)));

    expect(photo.name, endsWith('_front.png'));
    expect(img.decodePng(await photo.readAsBytes())!.width, 2500);
  });

  test('не чіпає мале фото, якщо копія не менша', () async {
    final bytes = img.encodeJpg(halves(400, 300), quality: 30);

    expect(await (await save('small.jpg', bytes)).readAsBytes(), bytes);
  });

  test('зберігає оригінал, якщо стиснути не вдалося', () async {
    final bytes =
        Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(20, 0)]);
    final photo = await save('scaled_1.heic', bytes);

    expect(photo.name, endsWith('_front.jpg'));
    expect(await photo.readAsBytes(), bytes);
  });

  test('на iOS не стискає вдруге', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final bytes = img.encodeJpg(halves(3000, 1000), quality: 95);

    expect(await (await save('ios.jpg', bytes)).readAsBytes(), bytes);
  });
}
