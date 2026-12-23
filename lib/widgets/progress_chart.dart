import 'package:flutter/material.dart';
import '../theme.dart';
import '../utils/ru_date.dart';

// Линия прогресса в одном упражнении. По горизонтали настоящее время,
// рекорд (или последняя точка при markLast) отмечен крупной точкой с подписью.
class ProgressChart extends StatelessWidget {
  final List<(DateTime, double)> points; // от старых к новым
  final String unit;
  final bool markLast;
  const ProgressChart(
      {super.key, required this.points, required this.unit, this.markLast = false});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final small = text.bodySmall?.copyWith(color: context.c.muted);
    final first = points.first, last = points.last;
    return Column(
      children: [
        Semantics(
          label: 'От ${formatWeight(first.$2)} до ${formatWeight(last.$2)} $unit',
          child: SizedBox(
            height: 180,
            width: double.infinity,
            child: CustomPaint(
              painter: _LinePainter(points, unit, context.c, text.titleLarge!, small!, markLast),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(formatRuShort(first.$1), style: small),
            Text(formatRuShort(last.$1), style: small),
          ],
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<(DateTime, double)> points;
  final String unit;
  final Palette c;
  final TextStyle bold;
  final TextStyle small;
  final bool markLast;
  _LinePainter(this.points, this.unit, this.c, this.bold, this.small, this.markLast);

  void _label(Canvas canvas, Size size, String text, TextStyle style, Offset at) {
    final p = TextPainter(
        text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr,
        locale: const Locale('ru')) // иначе шрифт берёт болгарские к и г
      ..layout();
    final x = (at.dx - p.width / 2).clamp(0.0, size.width - p.width);
    p.paint(canvas, Offset(x, at.dy - p.height / 2));
    p.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final values = [for (final p in points) p.$2];
    // линия идёт вниз: подпись под точкой, иначе она ляжет на линию
    final below = markLast && values.length > 1 && values[values.length - 2] > values.last;
    const top = 44.0, side = 8.0;
    final bottom = below ? 46.0 : 30.0;
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    final days = daysBetween(points.first.$1, points.last.$1);
    Offset at(int i) => Offset(
          side +
              (days == 0 ? 0.5 : daysBetween(points.first.$1, points[i].$1) / days) *
                  (size.width - 2 * side),
          high == low
              ? size.height / 2
              : size.height -
                  bottom -
                  (values[i] - low) / (high - low) * (size.height - top - bottom),
        );

    canvas.drawLine(Offset(0, size.height - 1), Offset(size.width, size.height - 1),
        Paint()..color = c.line);
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = c.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    final best = markLast ? values.length - 1 : values.indexOf(high);
    for (var i = 0; i < values.length; i++) {
      canvas.drawCircle(at(i), i == best ? 7 : 4, Paint()..color = c.accent);
    }
    _label(canvas, size, '${formatWeight(values[best])} $unit', bold,
        at(best) + Offset(0, below ? 24 : -26));
    if (best != 0) {
      _label(canvas, size, '${formatWeight(values.first)} $unit', small,
          at(0) + const Offset(0, 18));
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => old.points != points || old.c != c;
}
