import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/exercise.dart';
import '../models/profile_model.dart';
import '../models/training_profile.dart';
import 'body_figure.dart';

// Манекен, который делает упражнение. Нет картинки: обычный манекен с подсветкой.
// Картинки готовит tool/make_exercises.py.
class ExerciseArt extends StatelessWidget {
  final Exercise exercise;
  final Map<String, Color> colors; // для обычного манекена
  final BodyView view;
  const ExerciseArt(this.exercise, {super.key, required this.colors, this.view = BodyView.both});

  static const _files = {
    'Приседания со штангой': 1,
    'Жим штанги лёжа': 2,
    'Становая тяга': 3,
    'Подтягивания': 4,
    'Отжимания от пола': 5,
    'Тяга штанги в наклоне': 6,
    'Выпады с гантелями': 7,
    'Планка': 8,
  };

  static String? assetFor(String name, Sex sex) => _files.containsKey(name)
      ? 'assets/exercises/${sex.name}_${_files[name]}.webp'
      : null;

  @override
  Widget build(BuildContext context) {
    final sex = context.watch<ProfileModel?>()?.profile?.sex ?? Sex.male;
    final asset = assetFor(exercise.name, sex);
    if (asset == null) return BodyFigure(view: view, colors: colors);
    return Image.asset(asset,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Как выполнять: ${exercise.name}');
  }
}
