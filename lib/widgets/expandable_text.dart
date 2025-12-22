// ../widgets/expandable_text.dart

import 'package:flutter/material.dart';

class ExpandableText extends StatefulWidget {
  final String text;
  final int trimLines;

  const ExpandableText({
    super.key,
    required this.text,
    this.trimLines = 5, // за замовчуванням 5 рядків
  });

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    // LayoutBuilder дає реальні обмеження по ширині контейнера,
    // тому TextPainter лягає так само, як і реальний Text.
    return LayoutBuilder(
      builder: (context, constraints) {
        final defaultStyle = DefaultTextStyle.of(context).style;
        final textSpan = TextSpan(text: widget.text, style: defaultStyle);

        final tp = TextPainter(
          text: textSpan,
          maxLines: widget.trimLines,
          textDirection: Directionality.of(context),
          textScaleFactor: MediaQuery.textScaleFactorOf(context),
        )..layout(maxWidth: constraints.maxWidth);

        final isOverflowing = tp.didExceedMaxLines;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.text,
              style: defaultStyle,
              maxLines: _isExpanded ? null : widget.trimLines,
              overflow: _isExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
            ),
            if (isOverflowing) // показуємо кнопку тільки коли є overflow
              GestureDetector(
                onTap: () => setState(() => _isExpanded = !_isExpanded),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6.0),
                  child: Text(
                    _isExpanded ? "Згорнути" : "Показати більше",
                    style: const TextStyle(color: Colors.blue),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
