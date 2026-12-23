import 'package:flutter/material.dart';

/// Дані не прочиталися: це не те саме, що порожня колекція.
class LoadError extends StatelessWidget {
  const LoadError({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Не вдалося прочитати колекцію"),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text("Спробувати ще раз"),
            ),
          ],
        ),
      );
}
