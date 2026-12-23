// ignore_for_file: avoid_relative_lib_imports
import 'package:fit_track/models/exercise.dart';
import '../server/lib/exercise_seed.dart';

// тот же справочник, что сеет сервер: тесты проверяют реальные данные
final library = [
  for (var i = 0; i < exerciseSeed.length; i++)
    Exercise(
      id: i + 1,
      name: exerciseSeed[i].name,
      muscleGroup: exerciseSeed[i].group,
      description: exerciseSeed[i].description,
      technique: exerciseSeed[i].technique,
      equipment: exerciseSeed[i].equipment,
      level: exerciseSeed[i].level,
      secondary: exerciseSeed[i].secondary,
      measure: Measure.values.byName(exerciseSeed[i].measure),
      compound: exerciseSeed[i].compound,
      startRatio: exerciseSeed[i].startRatio,
    ),
];

Exercise named(String name) => library.firstWhere((e) => e.name == name);
