import 'package:flutter/material.dart';
import 'package:rhythmo/core/design/tokens.dart';

/// What a song without a cover shows: five sound bars whose heights come
/// from [seed], so each song keeps its own small rhythm. Drawn on
/// [artworkTint], which is dark in both themes, so the bars are always light.
class RhythmoCoverRhythm extends StatelessWidget {
  const RhythmoCoverRhythm({
    super.key,
    required this.seed,
    required this.size,
    this.color = RhythmoColors.onSurfaceVariant,
  });

  final String seed;

  /// The width and height of the bars' box, not of the cover around it.
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Center(
        child: CustomPaint(
          size: Size.square(size),
          painter: _BarsPainter(coverRhythm(seed), color),
        ),
      );
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter(this.heights, this.color);

  final List<double> heights;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Bars and gaps share the width: n bars and n - 1 gaps of 0.6 a bar.
    final n = heights.length;
    final bar = size.width / (n + (n - 1) * 0.6);
    final paint = Paint()..color = color;
    for (final (i, share) in heights.indexed) {
      final height = size.height * share;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * bar * 1.6, (size.height - height) / 2, bar, height),
          Radius.circular(bar / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.color != color || !identical(old.heights, heights);
}
