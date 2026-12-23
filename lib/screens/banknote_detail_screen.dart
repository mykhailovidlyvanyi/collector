// ../screens/banknote_detail_screen.dart

import 'dart:async';

import 'package:flutter/material.dart';
import '../models/banknote.dart';
import 'banknote_form_screen.dart';
import '../db/database_helper.dart';
import 'photo_viewer_screen.dart';
import '../utils/file_utils.dart';
import '../widgets/banknote_image_view.dart';
import '../widgets/expandable_text.dart';
import '../widgets/load_error.dart';

class BanknoteDetailScreen extends StatefulWidget {
  final Banknote note;
  const BanknoteDetailScreen({super.key, required this.note});

  @override
  State<BanknoteDetailScreen> createState() => _BanknoteDetailScreenState();
}

class _BanknoteDetailScreenState extends State<BanknoteDetailScreen> {
  Banknote? _note;
  bool _loadFailed = false;
  StreamSubscription<void>? _externalChanges;

  @override
  void initState() {
    super.initState();
    _loadNote();
    _externalChanges =
        DatabaseHelper.instance.externalChanges.listen((_) => _loadNote());
  }

  @override
  void dispose() {
    _externalChanges?.cancel();
    super.dispose();
  }

  Future<void> _loadNote() async {
    final Banknote? freshNote;
    try {
      freshNote =
          await DatabaseHelper.instance.getBanknoteById(widget.note.id!);
    } catch (e) {
      debugPrint("❌ Не вдалося прочитати банкноту: $e");
      if (mounted) setState(() => _loadFailed = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _loadFailed = false;
      _note = freshNote ?? widget.note;
    });
  }

  Future<void> _deleteNoteAndFiles(Banknote note) async {
    try {
      // 1. Видаляємо запис у БД
      await DatabaseHelper.instance.deleteBanknote(note.id!);

      // 2. Якщо успішно, видаляємо пов’язані файли через FileUtils
      // Банкноти вже немає, тому збій тут не є помилкою видалення.
      await FileUtils.deleteStoredPhoto(note.frontImagePath, "front image");
      await FileUtils.deleteStoredPhoto(note.backImagePath, "back image");

      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint("❌ Помилка при видаленні банкноти: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Помилка при видаленні банкноти")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {

    if (_loadFailed) {
      return Scaffold(appBar: AppBar(), body: LoadError(onRetry: _loadNote));
    }

    final note = _note;
    if (note == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final hasCurrencyName = note.currencyName?.isNotEmpty == true;

    String appBarTitleText = "";
    if (hasCurrencyName) {
      appBarTitleText = "${note.currencyName}, ${note.denomination}";
    } else {
      appBarTitleText = "${note.country}, ${note.denomination}";
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
            appBarTitleText,
            overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => BanknoteFormScreen(note: note)),
              );
              _loadNote(); // після повернення підвантажуємо актуальні дані
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text("Підтвердження видалення"),
                  content: const Text("Ви дійсно хочете видалити цю банкноту?"),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text("Скасувати"),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text(
                        "Видалити",
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              );

              if (confirm == true) {
                await _deleteNoteAndFiles(note);
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          BanknoteImageView(
            imagePath: note.frontImagePath,
            allImagePaths: [note.frontImagePath, note.backImagePath],
            initialIndex: 0,
          ),
          const SizedBox(height: 8),
          BanknoteImageView(
            imagePath: note.backImagePath,
            allImagePaths: [note.frontImagePath, note.backImagePath],
            initialIndex: 1,
          ),
          const Divider(),
          Text("Валюта: ${note.currencyName?.isNotEmpty == true ? note.currencyName : "-"}"),
          // if (note.currencyName?.isNotEmpty == true)
          //   Text("Валюта: ${note.currencyName}"),
          Text("Номінал: ${note.denomination}"),
          Text("Країна: ${note.country?.isNotEmpty == true ? note.country : "-"}"),
          Text("Рік: ${note.year?.toString() ?? "-"}"),

          const SizedBox(height: 10),
          Text("Моя банкнота:", style: TextStyle(fontWeight: FontWeight.bold)),
          ExpandableText(
            text: note.description?.isNotEmpty == true ? note.description! : "",
            trimLines: 3,
          ),
          const SizedBox(height: 10),
          Text("Про банкноту:", style: TextStyle(fontWeight: FontWeight.bold)),
          ExpandableText(
            text: note.details?.isNotEmpty == true ? note.details! : "",
            trimLines: 3,
          ),
        ],
      ),
    );
  }
}
