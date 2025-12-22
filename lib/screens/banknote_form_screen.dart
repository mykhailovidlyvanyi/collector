// ../screens/banknote_form_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import '../db/database_helper.dart';
import '../models/banknote.dart';
import '../utils/image_utils.dart';
import '../utils/logger_utils.dart';
import '../utils/file_utils.dart';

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

  File? _frontImage;
  File? _backImage;

  final List<File> _tempFrontImages = [];
  final List<File> _tempBackImages = [];

  String? _oldFrontPath;
  String? _oldBackPath;

  bool _saved = false; // прапорець чи було збереження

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

      AppPaths.resolveImagePath(widget.note!.frontImagePath).then((path) {
        if (mounted) setState(() => _frontImage = File(path));
      });
      AppPaths.resolveImagePath(widget.note!.backImagePath).then((path) {
        if (mounted) setState(() => _backImage = File(path));
      });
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

    if (source == null) return;

    final picked = await picker.pickImage(source: source);
    if (picked != null) {
      final storedName = await AppPaths.saveToDocsReturnName(
        File(picked.path),
        isFront ? "front" : "back",
      );
      final fullPath = await AppPaths.resolveImagePath(storedName);
      final newFile = File(fullPath);

      logMsg("ADD", "Додано ${isFront ? "лицьове" : "зворотне"} фото: $fullPath");

      setState(() {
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

  Future<void> _saveBanknote() async {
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
        frontImagePath: p.basename(_frontImage!.path),
        backImagePath: p.basename(_backImage!.path),
      );

      if (widget.note == null) {
        await DatabaseHelper.instance.insertBanknote(newNote);
      } else {
        await DatabaseHelper.instance.updateBanknote(newNote);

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

      _saved = true;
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
    return Scaffold(
      appBar: AppBar(
        title:
        Text(widget.note == null ? "Додати банкноту" : "Редагувати банкноту"),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _discardAndExit,
        ),
      ),
      body: SingleChildScrollView(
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
                            : Image.file(_frontImage!, height: 120),
                        ElevatedButton.icon(
                          onPressed: () => _pickImage(true),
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
                            : Image.file(_backImage!, height: 120),
                        ElevatedButton.icon(
                          onPressed: () => _pickImage(false),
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
                onPressed: _saveBanknote,
                icon: const Icon(Icons.save),
                label: const Text("Зберегти"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
