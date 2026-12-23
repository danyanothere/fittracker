import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';

// Знак FitTrack, вариант 2 из docs/icons/make.py. Меняется вместе с иконкой приложения.
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Логотип FitTrack',
        child: CustomPaint(
            size: Size.square(size), painter: _LogoPainter(context.c.text, context.c.accent)),
      );
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.plates, this.bar);
  final Color plates;
  final Color bar;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 800);
    canvas.translate(400, 400);
    canvas.rotate(-24 * math.pi / 180);
    void pill(double x, double w, double h, double r, Color color) => canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(x, 0), width: w, height: h), Radius.circular(r)),
        Paint()..color = color);
    for (final side in const [-1, 1]) {
      pill(side * 192, 112, 450, 56, plates);
      pill(side * 320, 92, 262, 46, plates);
    }
    pill(0, 226, 104, 30, bar);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.plates != plates || old.bar != bar;
}
