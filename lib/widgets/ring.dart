import 'dart:math' as math;
import 'package:flutter/material.dart';

// Кольцо прогресса: таймер отдыха.
class RingPainter extends CustomPainter {
  final double progress;
  final Color track;
  final Color fill;
  final double stroke;

  RingPainter({required this.progress, required this.track, required this.fill, this.stroke = 14});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset(stroke / 2, stroke / 2) &
        Size(size.width - stroke, size.height - stroke);
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    final fillPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = fill;
    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, fillPaint);
  }

  @override
  bool shouldRepaint(covariant RingPainter old) =>
      old.progress != progress || old.fill != fill || old.track != track;
}
