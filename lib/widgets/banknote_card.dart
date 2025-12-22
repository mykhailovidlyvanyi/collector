// ../widgets/banknote_card.dart

import 'dart:io';
import 'package:flutter/material.dart';
import '../models/banknote.dart';
import '../utils/image_utils.dart';

class BanknoteCard extends StatelessWidget {
  final Banknote note;
  final VoidCallback onTap;

  const BanknoteCard({super.key, required this.note, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final currency = note.currencyName?.isNotEmpty == true
        ? note.currencyName!
        : "";

    final hasCountry = note.country?.isNotEmpty == true;
    final hasYear = note.year != null; // ⬅️ тепер int?, перевірка на null

    String subtitleText = "";
    if (hasCountry && hasYear) {
      subtitleText = "${note.country}, ${note.year}";
    } else if (hasCountry) {
      subtitleText = note.country!;
    } else if (hasYear) {
      subtitleText = note.year.toString(); // ⬅️ перетворюємо у String
    }

    return Card(
      child: ListTile(
        leading: FutureBuilder<String>(
          future: AppPaths.resolveImagePath(note.frontImagePath),
          builder: (context, snapshot) {
            if (snapshot.hasData && File(snapshot.data!).existsSync()) {
              return Image.file(
                File(snapshot.data!),
                width: 60,
                height: 60,
                fit: BoxFit.cover,
              );
            } else {
              return const Icon(Icons.broken_image, size: 60);
            }
          },
        ),
        title: Text(
          "${currency.isNotEmpty ? "$currency " : ""}${note.denomination}",
        ),
        subtitle: Text(subtitleText),
        onTap: onTap,
      ),
    );
  }
}
