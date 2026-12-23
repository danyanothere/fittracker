import 'dart:ui';
import 'package:path_parsing/path_parsing.dart';

// строка контура из SVG в Path для рисования
Path parseSvgPath(String d) {
  final proxy = _FlutterPath();
  writeSvgPathDataToPath(d, proxy);
  return proxy.path;
}

class _FlutterPath extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}
