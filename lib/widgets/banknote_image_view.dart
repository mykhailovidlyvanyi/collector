// ../widgets/banknote_image_view.dart

import 'package:flutter/material.dart';
import '../storage/photo_file.dart';
import '../screens/photo_viewer_screen.dart';

class BanknoteImageView extends StatelessWidget {
  final String imagePath;
  final List<String> allImagePaths;
  final int initialIndex;
  final double height;

  const BanknoteImageView({
    super.key,
    required this.imagePath,
    required this.allImagePaths,
    required this.initialIndex,
    this.height = 200,
  });

  void _openPhotoViewer(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PhotoViewerScreen(
          imagePaths: allImagePaths,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PhotoFile>(
      future: PhotoFile.resolve(imagePath),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return SizedBox(
            height: height,
            child: const Center(child: CircularProgressIndicator()),
          );
        }

        if (!snapshot.hasData || !snapshot.data!.existsSync()) {
          return SizedBox(
            height: height,
            child: const Center(child: Icon(Icons.broken_image, size: 100)),
          );
        }

        return GestureDetector(
          onTap: () => _openPhotoViewer(context),
          child: Image(
            image: snapshot.data!.thumbnail(1200),
            height: height,
            fit: BoxFit.contain,
          ),
        );
      },
    );
  }
}
