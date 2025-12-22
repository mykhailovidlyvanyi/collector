// ../screens/photo_viewer_screen.dart
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/painting.dart';
import 'dart:typed_data';
import '../utils/image_utils.dart';

class PhotoViewerScreen extends StatefulWidget {
  final List<String> imagePaths;
  final int initialIndex;

  const PhotoViewerScreen({
    super.key,
    required this.imagePaths,
    this.initialIndex = 0,
  });

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen>
    with SingleTickerProviderStateMixin {
  final TransformationController _transformationController =
  TransformationController();
  AnimationController? _animationController;
  Animation<Matrix4>? _animation;
  TapDownDetails? _doubleTapDetails;

  late PageController _pageController;
  int _currentIndex = 0;
  int _rotationDegrees = 0;
  bool _isEditing = false; // 🆕 режим редагування

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
    _currentIndex = widget.initialIndex;

    _animationController =
    AnimationController(vsync: this, duration: const Duration(milliseconds: 250))
      ..addListener(() {
        _transformationController.value = _animation!.value;
      });
  }

  @override
  void dispose() {
    _animationController?.dispose();
    _transformationController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    final currentMatrix = _transformationController.value;
    final double currentScale = currentMatrix.getMaxScaleOnAxis();
    final targetMatrix = Matrix4.identity();

    if (currentScale > 1.0) {
      _animateReset(currentMatrix, targetMatrix);
    } else {
      final position = _doubleTapDetails!.localPosition;
      final zoomed = Matrix4.identity()
        ..translate(-position.dx, -position.dy)
        ..scale(2.0);
      _animateReset(currentMatrix, zoomed);
    }
  }

  void _animateReset(Matrix4 begin, Matrix4 end) {
    _animation = Matrix4Tween(begin: begin, end: end).animate(
      CurvedAnimation(parent: _animationController!, curve: Curves.easeOut),
    );
    _animationController!.forward(from: 0);
  }

  void _enterEditMode() {
    setState(() {
      _isEditing = true;
      _rotationDegrees = 0;
    });
  }

  void _cancelEdit() {
    setState(() {
      _isEditing = false;
      _rotationDegrees = 0;
    });
  }

  void _applyRotation(int delta) {
    setState(() {
      _rotationDegrees = (_rotationDegrees + delta) % 360;
    });
  }

  Future<void> _saveRotation() async {
    try {
      final resolved =
      await AppPaths.resolveImagePath(widget.imagePaths[_currentIndex]);
      final file = File(resolved);
      //final file = File("/wrong/path/to/image.jpg"); // щоб перевірити помилку (розкоментувати цей рядок і закоментувати попередній)

      if (!file.existsSync()) {
        throw Exception("Файл не знайдено");
      }

      final bytes = await file.readAsBytes();
      //final bytes = Uint8List(0); // щоб перевірити помилку (розкоментувати цей рядок і закоментувати попередній)
      final original = img.decodeImage(bytes);
      if (original == null) {
        throw Exception("Не вдалося декодувати зображення");
      }

      final rotated = img.copyRotate(original, angle: _rotationDegrees);
      await file.writeAsBytes(img.encodeJpg(rotated, quality: 95));

      // 🔄 очищення кешу зображень
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();

      setState(() {
        _rotationDegrees = 0;
        _isEditing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("✅ Зображення збережено")),
        );
      }
    } catch (e, stack) {
      debugPrint("❌ Помилка збереження зображення: $e\n$stack");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("❌ Помилка збереження: $e")),
        );
      }
    }
  }

  Widget _buildImage(String imagePath) {
    return FutureBuilder<String>(
      future: AppPaths.resolveImagePath(imagePath),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData) {
          return const Center(
            child: Icon(Icons.broken_image, color: Colors.white, size: 100),
          );
        }

        final file = File(snapshot.data!);
        final imageWidget = file.existsSync()
            ? Image.file(file)
            : const Icon(Icons.broken_image, color: Colors.white, size: 100);

        return GestureDetector(
          onDoubleTapDown: (details) => _doubleTapDetails = details,
          onDoubleTap: _handleDoubleTap,
          child: InteractiveViewer(
            transformationController: _transformationController,
            panEnabled: true,
            minScale: 1.0,
            maxScale: 4.0,
            child: Transform.rotate(
              angle: _rotationDegrees * math.pi / 180,
              child: Center(child: imageWidget),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCounter() {
    if (widget.imagePaths.length <= 1) return const SizedBox.shrink();

    return Positioned(
      bottom: 20,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.6),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            "${_currentIndex + 1}/${widget.imagePaths.length}",
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ),
      ),
    );
  }

  Widget _buildRotationButtons() {
    return SafeArea(
      minimum: const EdgeInsets.only(bottom: 40),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton.filled(
              onPressed: () => _applyRotation(-90),
              icon: const Icon(Icons.rotate_left),
              tooltip: 'Rotate -90°',
            ),
            IconButton.filled(
              onPressed: () => _applyRotation(90),
              icon: const Icon(Icons.rotate_right),
              tooltip: 'Rotate 90°',
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        leading: _isEditing
            ? IconButton(
          icon: const Icon(Icons.close), // Cancel
          onPressed: _cancelEdit,
          tooltip: 'Discard',
        )
            : null,
        actions: [
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.check), // Save
              onPressed: _rotationDegrees == 0 ? null : _saveRotation,
              tooltip: 'Save',
            )
          else
            IconButton(
              icon: const Icon(Icons.rotate_right),
              onPressed: _enterEditMode,
              tooltip: 'Rotate',
            ),
        ],
      ),
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.imagePaths.length,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
                _transformationController.value = Matrix4.identity();
                _rotationDegrees = 0;
              });
            },
            itemBuilder: (context, index) {
              return _buildImage(widget.imagePaths[index]);
            },
          ),
          _buildCounter(),
          if (_isEditing) _buildRotationButtons(),
        ],
      ),
    );
  }
}