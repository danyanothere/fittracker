import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_settings.dart';
import '../models/exercise.dart';
import '../models/profile_model.dart';
import '../models/training_profile.dart';
import '../theme.dart';
import 'body_map.dart';

enum BodyView { front, back, both }

// Манекен. colors красит группы мышц, остальное нейтральное, цвета меняются
// плавно, тап по мышце возвращает её группу. Пол берётся из анкеты.
class BodyFigure extends StatelessWidget {
  final Map<String, Color> colors;
  final BodyView view;
  final Map<String, double>? readiness; // вместо colors: красит по шкале готовности
  final ValueChanged<String>? onSelect;
  final Sex? sex;

  const BodyFigure({
    super.key,
    this.colors = const {},
    this.view = BodyView.both,
    this.readiness,
    this.onSelect,
    this.sex,
  });

  // с какой стороны лучше видно эту группу
  static BodyView viewFor(String muscle) => muscle == 'Спина' ? BodyView.back : BodyView.front;

  // картинки заранее в памяти, чтобы мышцы не появлялись позже тела
  static Future<void> precache(BuildContext context, Sex sex) => Future.wait([
    for (final side in const ['front', 'back']) ...[
      precacheImage(AssetImage(_asset(sex, side)), context),
      for (final m in _musclesOf(side)) precacheImage(AssetImage(_asset(sex, side, m)), context),
    ],
  ]);

  static const _files = {
    'Грудь': 'chest',
    'Плечи': 'shoulders',
    'Руки': 'arms',
    'Кор': 'core',
    'Ноги': 'legs',
    'Спина': 'back',
  };

  static String _asset(Sex sex, String side, [String? muscle]) =>
      'assets/body/${sex.name}_$side${muscle == null ? '' : '_${_files[muscle]}'}.webp';

  static List<String> _musclesOf(String side) => [
    for (final m in _files.keys)
      if (m != (side == 'front' ? 'Спина' : 'Грудь') && (m != 'Кор' || side == 'front')) m,
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final who = sex ?? context.watch<ProfileModel?>()?.profile?.sex ?? Sex.male;
    final states = readiness?.map((m, v) => MapEntry(m, MuscleState.of(v)));
    final target = states?.map((m, s) => MapEntry(m, c.state(s))) ?? colors;
    final marks = (context.watch<AppSettings?>()?.patterns ?? false)
        ? states ?? const <String, MuscleState>{}
        : const <String, MuscleState>{};
    final sides = [if (view != BodyView.back) 'front', if (view != BodyView.front) 'back'];
    const one = 528 / 994;
    return Semantics(
      label: 'Фигура с мышцами: ${trackedMuscles.join(', ')}',
      child: AspectRatio(
        aspectRatio: one * sides.length,
        child: Row(
          children: [
            for (final side in sides)
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: one,
                    child: LayoutBuilder(
                      builder: (_, box) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: onSelect == null
                            ? null
                            : (d) {
                                final p = d.localPosition;
                                final m = hit(who, side, p.dx / box.maxWidth, p.dy / box.maxHeight);
                                if (m != null) onSelect!(m);
                              },
                        child: _side(context, who, side, target, marks),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // мышца под пальцем, а если промахнулись, то ближайшая в пределах 40 пикселей рисунка
  @visibleForTesting
  static String? hit(Sex sex, String side, double x, double y) {
    final map = bodyMaps['${sex.name}_$side']!;
    final cx = (x * map.first.length).floor(), cy = (y * map.length).floor();
    String? found;
    var best = 26;
    for (var j = -5; j <= 5; j++) {
      for (var i = -5; i <= 5; i++) {
        final r = cy + j, k = cx + i, d = i * i + j * j;
        if (d >= best || r < 0 || r >= map.length || k < 0 || k >= map.first.length) continue;
        final g = map[r].codeUnitAt(k) - 48;
        if (g > 0) {
          best = d;
          found = bodyMapGroups[g];
        }
      }
    }
    return found;
  }

  // Слои серые: умножение на цвет красит мышцу и оставляет объём.
  Widget _side(
    BuildContext context,
    Sex sex,
    String side,
    Map<String, Color> target,
    Map<String, MuscleState> marks,
  ) {
    Widget layer(String asset, Color color) => Image.asset(
      asset,
      color: color,
      colorBlendMode: BlendMode.modulate,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      excludeFromSemantics: true,
    );
    // край растянутой картинки даёт волосяную линию, срезаем один пиксель
    return ClipRect(
      clipper: const _Trim(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          layer(_asset(sex, side), context.c.bodyTone),
          for (final m in _musclesOf(side))
            TweenAnimationBuilder<Color?>(
              key: ValueKey(m),
              tween: ColorTween(end: target[m] ?? const Color(0x00FFFFFF)),
              duration: _duration(context),
              curve: Curves.easeInOut,
              builder: (_, color, _) {
                if (color == null || color.a == 0) return const SizedBox();
                final image = layer(_asset(sex, side, m), color);
                final mark = marks[m];
                if (mark == null || mark == MuscleState.ready) return image;
                return ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (_) => _patternOf(mark),
                  child: image,
                );
              },
            ),
        ],
      ),
    );
  }

  static Duration _duration(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 250);
}

class _Trim extends CustomClipper<Rect> {
  const _Trim();
  @override
  Rect getClip(Size size) => (Offset.zero & size).deflate(1);
  @override
  bool shouldReclip(_Trim old) => false;
}

// Узоры для тех, кто плохо различает цвета: усталая мышца в полоску,
// восстановление в точку, готовая сплошная. Плитка 8 на 8, нарисована втрое крупнее.
final _patterns = <MuscleState, ui.Shader>{};

ui.Shader _patternOf(MuscleState state) => _patterns.putIfAbsent(state, () {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(3);
  final ink = Paint()
    ..color = Colors.black.withValues(alpha: 0.4)
    ..strokeWidth = 2;
  if (state == MuscleState.tired) {
    for (final x in const [-8.0, 0.0, 8.0]) {
      canvas.drawLine(Offset(x - 2, 10), Offset(x + 10, -2), ink);
    }
  } else {
    canvas.drawCircle(const Offset(4, 4), 1.3, ink);
  }
  final tile = recorder.endRecording().toImageSync(24, 24);
  return ImageShader(
    tile,
    TileMode.repeated,
    TileMode.repeated,
    Matrix4.diagonal3Values(1 / 3, 1 / 3, 1).storage,
    filterQuality: FilterQuality.medium,
  );
});
