import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../domain/daily_planner.dart' show PlanType;
import '../theme.dart';
import '../utils/svg_path.dart';
import 'app_icon_paths.dart';

export 'app_icon_paths.dart';

// Свой значок FitTrack: сплошная заливка, деталь вырезана насквозь,
// поэтому значок одинаково читается на любом фоне.
class AppIcon extends StatelessWidget {
  final AppIcons icon;
  final double size;
  final Color? color;
  const AppIcon(this.icon, {super.key, this.size = 24, this.color});

  static AppIcons ofState(MuscleState s) => switch (s) {
        MuscleState.tired => AppIcons.tired,
        MuscleState.recovering => AppIcons.healing,
        MuscleState.ready => AppIcons.ready,
      };

  static AppIcons ofPlan(PlanType t) => switch (t) {
        PlanType.strength => AppIcons.strength,
        PlanType.recovery => AppIcons.recovery,
        PlanType.match => AppIcons.match,
      };

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: Size.square(size),
          painter: _IconPainter(
              icon, color ?? context.c.text, MediaQuery.devicePixelRatioOf(context)),
        ),
      );
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon, this.color, this.ratio);
  final AppIcons icon;
  final Color color;
  final double ratio;

  static final _cache = <String, Path>{};
  static Path _path(String d) => _cache.putIfAbsent(d, () => parseSvgPath(d));

  // у этих деталь стоит рядом с основой, а не внутри неё
  static const _beside = {AppIcons.catalog, AppIcons.profile, AppIcons.sleep, AppIcons.recovery};

  // Вырезанной детали нужен отдельный слой, а он дорог для видеочипа телефона.
  // Поэтому значок рисуется один раз, дальше выводится готовая картинка.
  static final _ready = <(AppIcons, Color, int), ui.Image>{};

  @override
  void paint(Canvas canvas, Size size) {
    final side = (size.width * ratio).ceil();
    final image = _ready.putIfAbsent((icon, color, side), () {
      final recorder = ui.PictureRecorder();
      _draw(Canvas(recorder), Size.square(side.toDouble()));
      return recorder.endRecording().toImageSync(side, side);
    });
    canvas.drawImageRect(image, Offset.zero & Size.square(side.toDouble()), Offset.zero & size,
        Paint()..filterQuality = FilterQuality.medium);
  }

  void _draw(Canvas canvas, Size size) {
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.scale(size.width / 24);
    Paint pen({bool fill = false, bool cut = false, double width = 1.75}) => Paint()
      ..color = color
      ..blendMode = cut ? BlendMode.clear : BlendMode.srcOver
      ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final ball = icon == AppIcons.match; // швы мяча вырезаны
    final closed = icon.body.where((d) => d.endsWith('z'));
    for (final d in closed) {
      canvas.drawPath(_path(d), pen(fill: true));
      canvas.drawPath(_path(d), pen());
    }
    for (final d in icon.body.where((d) => !d.endsWith('z'))) {
      canvas.drawPath(_path(d), pen(cut: ball));
    }
    final beside = _beside.contains(icon);
    final cut = closed.isNotEmpty && !beside;
    for (final d in icon.detail) {
      // плечи профиля и подушка сна тоже сплошные
      if (ball || icon == AppIcons.profile || icon == AppIcons.sleep) {
        canvas.drawPath(_path(d), pen(fill: true, cut: cut));
      }
      canvas.drawPath(_path(d), pen(cut: cut, width: 1.9));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.icon != icon || old.color != color || old.ratio != ratio;
}
