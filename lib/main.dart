// main.dart

import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'db/database_helper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BanknotesApp());
}

class BanknotesApp extends StatelessWidget {
  const BanknotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Моя колекція банкнот",
      theme: ThemeData(primarySwatch: Colors.green),
      home: const HomeScreen(),
    );
  }
}
