// ../screens/banknote_form_screen.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../db/database_helper.dart';
import '../models/banknote.dart';
import '../storage/photo_file.dart';
import '../storage/unsupported_photo_exception.dart';
import '../utils/logger_utils.dart';
import '../utils/file_utils.dart';
import '../utils/photo_format.dart';
import '../widgets/load_error.dart';

class BanknoteFormScreen extends StatefulWidget {
  final Banknote? note; // null → створення, not null → редагування

  const BanknoteFormScreen({super.key, this.note});

  @override
  State<BanknoteFormScreen> createState() => _BanknoteFormScreenState();
}

class _BanknoteFormScreenState extends State<BanknoteFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _countryController = TextEditingController();
  final _denominationController = TextEditingController();
  final _yearController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _detailsController = TextEditingController();
  final _currencyController = TextEditingController();

  PhotoFile? _frontImage;
  PhotoFile? _backImage;

  final List<PhotoFile> _tempFrontImages = [];
  final List<PhotoFile> _tempBackImages = [];

  String? _oldFrontPath;
  String? _oldBackPath;

  bool _saved = false; // прапорець чи було збереження
  bool _storingPhoto = false; // вибране фото ще обробляється
  bool _saving = false; // банкнота ще записується
  bool _photosFailed = false; // наявні фото не прочиталися

  @override
  void initState() {
    super.initState();
    if (widget.note != null) {
      _countryController.text = widget.note!.country ?? '';
      _denominationController.text = widget.note!.denomination.toString();
      _yearController.text = widget.note!.year?.toString() ?? '';
      _descriptionController.text = widget.note!.description ?? '';
      _detailsController.text = widget.note!.details ?? '';
      _currencyController.text = widget.note!.currencyName ?? '';

      _oldFrontPath = widget.note!.frontImagePath;
      _oldBackPath = widget.note!.backImagePath;

      _loadPhotos(widget.note!);
    }
  }

  Future<void> _loadPhotos(Banknote note) async {
    try {
      final front = await PhotoFile.resolve(note.frontImagePath);
      final back = await PhotoFile.resolve(note.backImagePath);
      if (!mounted) return;
      setState(() {
        _photosFailed = false;
        _frontImage ??= front;
        _backImage ??= back;
      });
    } catch (e) {
      // Не можна показати «Немає фото»: заміна видалила б справжні фото.
      logMsg("LOAD-ERR", "Не вдалося прочитати фото: $e");
      if (mounted) setState(() => _photosFailed = true);
    }
  }

  Future<void> _pickImage(bool isFront) async {
    final picker = ImagePicker();

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text("Камера"),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text("Галерея"),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    // На телефоні плагін стискає фото ще до повернення з pickImage, тож форму
    // блокуємо одразу. У вебі не можна: старі браузери не повідомляють про
    // скасування вибору, і форма лишилася б заблокованою.
    if (!kIsWeb) setState(() => _storingPhoto = true);

    final XFile? picked;
    try {
      // У вебі фото стискає PhotoFile.save: плагін зіпсував би HEIC, залишивши
      // йому старе розширення з іншим вмістом. На Android теж: там плагін
      // псує дрібний малюнок, а його помилка закриває додаток.
      final pluginResizes =
          !kIsWeb && defaultTargetPlatform != TargetPlatform.android;
      final maxSide = pluginResizes ? maxPhotoSide.toDouble() : null;
      picked = await picker.pickImage(
        source: source,
        maxWidth: maxSide,
        maxHeight: maxSide,
        imageQuality: pluginResizes ? photoQuality : null,
      );
    } catch (e) {
      logMsg("ADD-ERR", "Не вдалося отримати фото: $e");
      if (mounted) setState(() => _storingPhoto = false);
      _showMessage(
          "Не вдалося отримати фото. Перевірте доступ до камери й галереї");
      return;
    }

    if (picked == null) {
      if (mounted) setState(() => _storingPhoto = false);
      return;
    }

    if (mounted) {
      setState(() => _storingPhoto = true);

      final PhotoFile newFile;
      try {
        newFile = await PhotoFile.save(picked, isFront ? "front" : "back");
      } catch (e) {
        logMsg("ADD-ERR", "Не вдалося додати фото: $e");
        if (mounted) {
          setState(() => _storingPhoto = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e is UnsupportedPhotoException
                  ? "Браузер не підтримує цей формат фото. Виберіть JPEG або PNG"
                  : "Не вдалося зберегти фото. Перевірте, чи вистачає місця"),
            ),
          );
        }
        return;
      }

      // Форму закрили, поки фото записувалося: воно вже нікому не потрібне.
      if (!mounted) {
        await FileUtils.deleteFileSafe(newFile, label: "невикористане фото");
        return;
      }

      logMsg("ADD", "Додано ${isFront ? "лицьове" : "зворотне"} фото: ${newFile.path}");

      setState(() {
        _storingPhoto = false;
        if (isFront) {
          _frontImage = newFile;
          _tempFrontImages.add(newFile);
        } else {
          _backImage = newFile;
          _tempBackImages.add(newFile);
        }
      });
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  /// Записує фото й банкноту. Повертає false, якщо нічого не збережено.
  Future<bool> _store(Banknote note) async {
    final original = widget.note;
    try {
      if (original != null) {
        // У браузері ту саму банкноту могли змінити в іншій вкладці.
        final stored =
            await DatabaseHelper.instance.getBanknoteById(original.id!);
        if (stored == null) {
          _showMessage("Цю банкноту вже видалено. Зміни не збережено");
          return false;
        }
        if (!mapEquals(stored.toMap(), original.toMap())) {
          _showMessage("Банкноту змінено в іншій вкладці. "
              "Закрийте форму й відкрийте її знову");
          return false;
        }
      }

      await _frontImage!.commit();
      await _backImage!.commit();

      if (original == null) {
        await DatabaseHelper.instance.insertBanknote(note);
      } else if (await DatabaseHelper.instance.updateBanknote(note) == 0) {
        throw StateError("Банкноти вже немає");
      }
      return true;
    } catch (e) {
      logMsg("SAVE-ERR", "Не вдалося зберегти банкноту: $e");
      for (final photo in [_frontImage!, _backImage!]) {
        try {
          await photo.rollback();
        } catch (e) {
          logMsg("SAVE-ERR", "Не вдалося прибрати фото ${photo.path}: $e");
        }
      }
      _showMessage(
          "Не вдалося зберегти банкноту. Перевірте, чи вистачає місця");
      return false;
    }
  }

  Future<void> _saveBanknote() async {
    if (_saving) return;

    // Перевірка групи полів
    if ((_countryController.text.isEmpty) &&
        (_currencyController.text.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Вкажіть країну або валюту")),
      );
      return;
    }

    if (_formKey.currentState!.validate() &&
        _frontImage != null &&
        _backImage != null) {
      final newNote = Banknote(
        id: widget.note?.id,
        country: _countryController.text,
        denomination: int.tryParse(_denominationController.text) ?? 0,
        year: int.tryParse(_yearController.text),
        description: _descriptionController.text,
        details: _detailsController.text,
        currencyName: _currencyController.text,
        frontImagePath: _frontImage!.name,
        backImagePath: _backImage!.name,
      );

      setState(() => _saving = true);
      if (!await _store(newNote)) {
        if (mounted) setState(() => _saving = false);
        return;
      }
      // Відтепер фото належать банкноті, хоч би як завершилося прибирання.
      _saved = true;

      if (widget.note != null) {
        await FileUtils.deleteReplacedFile(
          _oldFrontPath,
          _frontImage!.path,
          "лицьове",
        );
        await FileUtils.deleteReplacedFile(
          _oldBackPath,
          _backImage!.path,
          "зворотне",
        );
      }

      await FileUtils.deleteTemporaryFiles(_tempFrontImages, _frontImage!, "лицьове");
      await FileUtils.deleteTemporaryFiles(_tempBackImages, _backImage!, "зворотне");

      if (mounted) Navigator.pop(context);
    }
  }

  Future<void> _discardAndExit() async {
    if (!_saved) {
      await FileUtils.deleteCancelledFiles(_tempFrontImages, "лицьове");
      await FileUtils.deleteCancelledFiles(_tempBackImages, "зворотне");

      _tempFrontImages.clear();
      _tempBackImages.clear();
    }

    Navigator.pop(context);
  }

  @override
  void dispose() {
    _countryController.dispose();
    _denominationController.dispose();
    _yearController.dispose();
    _descriptionController.dispose();
    _detailsController.dispose();
    _currencyController.dispose();

    if (!_saved) {
      FileUtils.deleteOnDispose(_tempFrontImages, "лицьове");
      FileUtils.deleteOnDispose(_tempBackImages, "зворотне");
    }

    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    // Поки банкнота записується, форму не можна закрити.
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
      appBar: AppBar(
        title:
        Text(widget.note == null ? "Додати банкноту" : "Редагувати банкноту"),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _saving ? null : _discardAndExit,
        ),
      ),
      body: _photosFailed
          ? LoadError(onRetry: () => _loadPhotos(widget.note!))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // Currency name input field
              TextFormField(
                controller: _currencyController,
                decoration: const InputDecoration(labelText: "Валюта"),
                validator: (v) {
                  if ((v == null || v.isEmpty) &&
                      (_countryController.text.isEmpty)) {
                    return "Вкажіть країну або валюту";
                  }
                  return null;
                },
                textCapitalization: TextCapitalization.sentences,
              ),
              // Denomination input field
              TextFormField(
                controller: _denominationController,
                decoration: const InputDecoration(labelText: "Номінал"),
                validator: (v) =>
                v == null || v.isEmpty ? "Вкажіть номінал" : null,
                keyboardType: TextInputType.number,
              ),
              // Country input field
              TextFormField(
                controller: _countryController,
                decoration: const InputDecoration(labelText: "Країна"),
                validator: (v) {
                  if ((v == null || v.isEmpty) &&
                      (_currencyController.text.isEmpty)) {
                    return "Вкажіть країну або валюту";
                  }
                  return null;
                },
                textCapitalization: TextCapitalization.sentences,
              ),
              // Year input field
              TextFormField(
                controller: _yearController,
                decoration: const InputDecoration(labelText: "Рік випуску"),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v != null && v.isNotEmpty) {
                    final year = int.tryParse(v);
                    if (year == null || year < 1 || year > DateTime.now().year + 1) {
                      return "Некоректний рік";
                    }
                  }
                  return null;
                },
              ),
              // Details input field
              TextFormField(
                controller: _detailsController,
                decoration: const InputDecoration(
                    labelText: "Про банкноту (сюжет, факти)"),
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
              ),
              // Description input field
              TextFormField(
                controller: _descriptionController,
                decoration:
                const InputDecoration(labelText: "Моя банкнота (опис)"),
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 16),
              // Banknote pictures
              Row(
                children: [
                  Expanded(
                    child: Column(
                      children: [
                        _frontImage == null
                            ? const Text("Немає фото (лицьова)")
                            : Image(
                                image: _frontImage!.thumbnail(480),
                                height: 120),
                        ElevatedButton.icon(
                          onPressed:
                              _storingPhoto || _saving
                                  ? null
                                  : () => _pickImage(true),
                          icon: const Icon(Icons.add_photo_alternate),
                          label: const Text("Лицьова"),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      children: [
                        _backImage == null
                            ? const Text("Немає фото (зворотна)")
                            : Image(
                                image: _backImage!.thumbnail(480),
                                height: 120),
                        ElevatedButton.icon(
                          onPressed:
                              _storingPhoto || _saving
                                  ? null
                                  : () => _pickImage(false),
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: const Text("Зворотна"),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _storingPhoto || _saving ? null : _saveBanknote,
                icon: const Icon(Icons.save),
                label: const Text("Зберегти"),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
