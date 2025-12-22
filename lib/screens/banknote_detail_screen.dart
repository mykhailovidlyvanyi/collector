// ../screens/banknote_detail_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import '../models/banknote.dart';
import 'banknote_form_screen.dart';
import '../db/database_helper.dart';
import 'photo_viewer_screen.dart';
import '../utils/image_utils.dart';
import '../utils/file_utils.dart';
import '../widgets/banknote_image_view.dart';
import '../widgets/expandable_text.dart';

class BanknoteDetailScreen extends StatefulWidget {
  final Banknote note;
  const BanknoteDetailScreen({super.key, required this.note});

  @override
  State<BanknoteDetailScreen> createState() => _BanknoteDetailScreenState();
}

class _BanknoteDetailScreenState extends State<BanknoteDetailScreen> {
  Banknote? _note;

  @override
  void initState() {
    super.initState();
    _loadNote();
  }

  Future<void> _loadNote() async {
    final freshNote = await DatabaseHelper.instance.getBanknoteById(widget.note.id!);
    setState(() {
      _note = freshNote ?? widget.note;
    });
  }

  Future<void> _deleteNoteAndFiles(Banknote note) async {
    try {
      // 1. Видаляємо запис у БД
      await DatabaseHelper.instance.deleteBanknote(note.id!);

      // 2. Якщо успішно, видаляємо пов’язані файли через FileUtils
      if (note.frontImagePath.isNotEmpty) {
        final frontFile = File(await AppPaths.resolveImagePath(note.frontImagePath));
        await FileUtils.deleteFileSafe(frontFile, label: "front image");
      }

      if (note.backImagePath.isNotEmpty) {
        final backFile = File(await AppPaths.resolveImagePath(note.backImagePath));
        await FileUtils.deleteFileSafe(backFile, label: "back image");
      }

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
