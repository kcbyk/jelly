import 'package:flutter/material.dart';

/// Dark transparency checkerboard (editor preview only — never exported).
class Checkerboard extends StatelessWidget {
  const Checkerboard({super.key, this.cell = 12, this.radius = 20});

  final double cell;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: CustomPaint(painter: _CheckerPainter(cell), size: Size.infinite),
    );
  }
}

class _CheckerPainter extends CustomPainter {
  _CheckerPainter(this.cell);
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF111114));
    final p = Paint()..color = const Color(0xFF1A1A1F);
    final cols = (size.width / cell).ceil();
    final rows = (size.height / cell).ceil();
    for (var y = 0; y < rows; y++) {
      for (var x = (y.isEven ? 0 : 1); x < cols; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CheckerPainter old) => old.cell != cell;
}
