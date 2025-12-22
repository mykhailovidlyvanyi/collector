// ../screens/debug_files_screen.dart

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../screens/photo_viewer_screen.dart';
import '../utils/file_utils.dart';

class DebugFilesScreen extends StatefulWidget {
  const DebugFilesScreen({super.key});

  @override
  State<DebugFilesScreen> createState() => _DebugFilesScreenState();
}

class _DebugFilesScreenState extends State<DebugFilesScreen> {
  List<FileSystemEntity> _files = [];
  bool _dirExists = true;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    final dir = await getApplicationDocumentsDirectory();
    final docs = Directory(dir.path);

    if (await docs.exists()) {
      final files = docs.listSync();
      setState(() {
        _dirExists = true;
        _files = files
            .where((f) => f.path.endsWith(".jpg") || f.path.endsWith(".png"))
            .toList();
      });
    } else {
      print("[DEBUG] Documents directory does not exist yet: ${docs.path}");
      setState(() {
        _dirExists = false;
        _files = [];
      });
    }
  }

  Future<void> _deleteFile(File file) async {
    final success = await FileUtils.deleteFileSafe(file, label: "debug-photo");
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Видалено файл: ${file.path.split('/').last}")),
      );
      _loadFiles();
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;

    if (!_dirExists) {
      body = const Center(child: Text("Папка Documents ще не створена"));
    } else if (_files.isEmpty) {
      body = const Center(child: Text("Немає фото"));
    } else {
      body = ListView.builder(
        itemCount: _files.length,
        itemBuilder: (context, index) {
          final file = File(_files[index].path);
          return Card(
            child: ListTile(
              leading: GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PhotoViewerScreen(
                        imagePaths: _files.map((f) => f.path).toList(),
                        initialIndex: index,
                      ),
                    ),
                  );
                },
                child: Image.file(
                  file,
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                ),
              ),
              title: Text(file.path.split("/").last),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FutureBuilder<int>(
                    future: file.length(),
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        final kb = (snapshot.data! / 1024).toStringAsFixed(1);
                        return Text("Розмір: $kb KB");
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  Text(
                    file.path,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                    softWrap: true,
                  ),
                ],
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete, color: Colors.red),
                onPressed: () => _deleteFile(file),
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Debug: Фото у Documents"),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadFiles,
          )
        ],
      ),
      body: body,
    );
  }
}
