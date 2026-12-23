// ../screens/photo_viewer_screen.dart
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/painting.dart';
import 'dart:typed_data';
import '../db/database_helper.dart';
import '../storage/photo_file.dart';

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
  bool _isEditing = false;
  ScrollPhysics _physics = const BouncingScrollPhysics();

  // 🆕 Cache for resolved files
  List<PhotoFile?> _resolvedFiles = [];
  bool _isLoading = true;
  StreamSubscription<void>? _externalChanges;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
    _currentIndex = widget.initialIndex;

    // Initialize list with nulls
    _resolvedFiles = List<PhotoFile?>.filled(widget.imagePaths.length, null);

    _preloadImages();
    // Фото могли повернути в іншій вкладці: показуємо його актуальну версію.
    _externalChanges = DatabaseHelper.instance.externalChanges.listen((_) {
      if (mounted) setState(() {});
    });

    _animationController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 250))
      ..addListener(() {
        _transformationController.value = _animation!.value;
      });

    _transformationController.addListener(_onTransformationChange);
  }

  Future<void> _preloadImages() async {
    for (int i = 0; i < widget.imagePaths.length; i++) {
      try {
        final file = await PhotoFile.resolve(widget.imagePaths[i]);
        if (mounted) {
          setState(() {
            _resolvedFiles[i] = file;
          });
        }
      } catch (e) {
        debugPrint("❌ Не вдалося прочитати фото: $e");
      }
    }
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _onTransformationChange() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    // Using a threshold slightly above 1.0 to avoid flickering
    final newPhysics = scale > 1.001
        ? const NeverScrollableScrollPhysics()
        : const BouncingScrollPhysics();

    if (_physics != newPhysics) {
      setState(() {
        _physics = newPhysics;
      });
    }
  }

  @override
  void dispose() {
    _externalChanges?.cancel();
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

  /// Миша не гортає PageView, тому на комп'ютері потрібні кнопки.
  bool get _hasMouse => switch (defaultTargetPlatform) {
        TargetPlatform.macOS ||
        TargetPlatform.windows ||
        TargetPlatform.linux =>
          true,
        _ => false,
      };

  void _showPage(int index) {
    if (_isEditing || index < 0 || index >= widget.imagePaths.length) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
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
      final file = await PhotoFile.resolve(widget.imagePaths[_currentIndex]);

      if (!file.existsSync()) {
        throw Exception("Файл не знайдено");
      }

      final bytes = await file.readAsBytes();
      final original = img.decodeImage(bytes);
      if (original == null) {
        throw Exception("Не вдалося декодувати зображення");
      }

      final rotated = img.copyRotate(original, angle: _rotationDegrees);
      await file.writeAsBytes(img.encodeJpg(rotated, quality: 95));

      // 🔄 clear image cache
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();

      // Поворот уже записано: збій далі не має пропонувати зберегти його ще раз.
      if (mounted) {
        setState(() {
          _rotationDegrees = 0;
          _isEditing = false;
        });
      }

      // Refresh the current image in our local cache
      await _preloadImages();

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

  Widget _buildImage(int index) {
    final file = _resolvedFiles[index];

    if (_isLoading && file == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (file == null || !file.existsSync()) {
      return const Center(
        child: Icon(Icons.broken_image, color: Colors.white, size: 100),
      );
    }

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
          child: Center(
              child: Image(
            image: file.image,
            fit: BoxFit.contain,
            key: ValueKey(file.version),
          )),
        ),
      ),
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

  Widget _buildPageButton({required bool next}) {
    final target = _currentIndex + (next ? 1 : -1);
    if (target < 0 || target >= widget.imagePaths.length) {
      return const SizedBox.shrink();
    }

    return Align(
      alignment: next ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: IconButton.filled(
          onPressed: () => _showPage(target),
          icon: Icon(next ? Icons.chevron_right : Icons.chevron_left),
          tooltip: next ? 'Наступне фото' : 'Попереднє фото',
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
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              _showPage(_currentIndex - 1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              _showPage(_currentIndex + 1),
        },
        child: Focus(
          autofocus: true,
          child: Stack(
            children: [
              PageView.builder(
                physics: _physics,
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
                  return _buildImage(index);
                },
              ),
              _buildCounter(),
              if (_isEditing) _buildRotationButtons(),
              if (_hasMouse && !_isEditing) ...[
                _buildPageButton(next: false),
                _buildPageButton(next: true),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
