import 'package:flutter/material.dart';

/// A name that is always shown whole: at [style]'s size when it fits in [maxLines] lines, otherwise at the largest size down to [minSize] that
/// does. A name too long even then gets more lines instead of dots, and words are never broken while a smaller size keeps them whole.
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, required this.style, required this.minSize, this.maxLines = 2, this.textAlign = TextAlign.start});
  final String text;

  /// Needs a font size.
  final TextStyle style;
  final double minSize;
  final int maxLines;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final full = DefaultTextStyle.of(context).style.merge(style), scaler = MediaQuery.textScalerOf(context), direction = Directionality.of(context);
        bool fits(double size) {
          final p = TextPainter(text: TextSpan(text: text, style: full.copyWith(fontSize: size)), textDirection: direction, textScaler: scaler, maxLines: maxLines)..layout(maxWidth: box.maxWidth);
          // The widest word: wider than the line, it would be broken in the middle.
          final ok = !p.didExceedMaxLines && p.minIntrinsicWidth <= box.maxWidth;
          p.dispose();
          return ok;
        }

        var size = full.fontSize!;
        while (size > minSize && !fits(size)) {
          size = size - 0.5 < minSize ? minSize : size - 0.5;
        }
        return Text(text, textAlign: textAlign, style: style.copyWith(fontSize: size));
      });
}
