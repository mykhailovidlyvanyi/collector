/// Фото має формат, який цей браузер не вміє показувати.
class UnsupportedPhotoException implements Exception {
  const UnsupportedPhotoException(this.fileName);

  final String fileName;

  @override
  String toString() => "Формат фото не підтримується: $fileName";
}
