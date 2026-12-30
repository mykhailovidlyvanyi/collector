import 'dart:typed_data';

/// Найбільша сторона збереженого фото в пікселях.
const maxPhotoSide = 2500;

/// Якість JPEG від 0 до 100.
const photoQuality = 85;

/// Визначає HEIC за вмістом: ім'я та MIME-тип бувають хибними або порожніми.
bool isHeic(Uint8List bytes) {
  if (bytes.length < 12 || _ascii(bytes, 4) != 'ftyp') return false;
  const brands = {
    'heic', 'heix', 'heim', 'heis', 'hevc', 'hevx', 'mif1', 'msf1', //
  };
  return brands.contains(_ascii(bytes, 8));
}

bool isJpeg(Uint8List bytes) =>
    bytes.length > 2 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    bytes[2] == 0xFF;

bool isPng(Uint8List bytes) =>
    bytes.length > 4 && bytes[0] == 0x89 && _ascii(bytes, 1, 3) == 'PNG';

/// Розширення за вмістом: плагіни перекодовують фото, не змінюючи імені.
String photoExtension(Uint8List bytes, String fallback) {
  if (isJpeg(bytes)) return '.jpg';
  if (isPng(bytes)) return '.png';
  return fallback;
}

String _ascii(Uint8List bytes, int start, [int length = 4]) =>
    String.fromCharCodes(bytes, start, start + length);
