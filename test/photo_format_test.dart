import 'dart:typed_data';

import 'package:collector/utils/photo_format.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _ftyp(String brand) =>
    Uint8List.fromList([0, 0, 0, 24, ...'ftyp$brand'.codeUnits]);

void main() {
  test('розпізнає HEIC за вмістом', () {
    expect(isHeic(_ftyp('heic')), isTrue);
    expect(isHeic(_ftyp('mif1')), isTrue);
    expect(isHeic(_ftyp('avif')), isFalse);
    expect(isHeic(_ftyp('isom')), isFalse);
    expect(isHeic(Uint8List(0)), isFalse);
  });

  test('розпізнає JPEG і PNG', () {
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
    final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D]);
    expect(isJpeg(jpeg), isTrue);
    expect(isPng(jpeg), isFalse);
    expect(isPng(png), isTrue);
    expect(isHeic(png), isFalse);
    expect(photoExtension(jpeg, '.heic'), '.jpg');
    expect(photoExtension(png, '.jpg'), '.png');
    expect(photoExtension(_ftyp('avif'), '.avif'), '.avif');
  });
}
