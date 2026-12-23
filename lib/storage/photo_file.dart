// Фото банкноти: файл у Documents на телефоні, запис в IndexedDB у браузері.
// Обидві реалізації мають однаковий API.
export 'photo_file_io.dart' if (dart.library.js_interop) 'photo_file_web.dart';
