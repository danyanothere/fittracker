import '../models/exercise.dart';
import '../models/training_profile.dart';
import '../models/workout_session.dart';
import '../utils/ru_date.dart';

// Что делать в упражнении сегодня: вес, цель по повторам или времени, пояснение.
class LoadTarget {
  final double weight;
  final int reps;
  final int seconds;
  final String note;
  const LoadTarget({this.weight = 0, this.reps = 0, this.seconds = 0, required this.note});
}

// Двойная прогрессия: сначала растут повторы до верхней границы,
// потом добавляется вес и повторы начинаются с нижней.
class Progression {
  static double step(Exercise e) => switch (e.equipment) {
        'barbell' => e.muscleGroup == 'Ноги' || e.name == 'Становая тяга' ? 5 : 2.5,
        'dumbbell' => e.muscleGroup == 'Ноги' ? 2 : 1,
        _ => 2.5,
      };

  static double round(Exercise e, double w) {
    final grid = e.equipment == 'dumbbell' ? 1.0 : 2.5;
    final min = e.equipment == 'barbell' ? 20.0 : grid; // пустой гриф 20 кг
    final v = (w / grid).round() * grid;
    return v < min ? min : v;
  }

  // последняя тренировка с этим упражнением до [day]
  static (WorkoutSession, ExerciseEntry)? last(
      Exercise e, List<WorkoutSession> sessions, DateTime day) {
    (WorkoutSession, ExerciseEntry)? best;
    for (final s in sessions) {
      if (daysBetween(s.day, day) <= 0) continue;
      if (best != null && !s.day.isAfter(best.$1.day)) continue;
      for (final entry in s.entries) {
        final same = entry.exerciseId == e.id || entry.name == e.name;
        if (same && entry.sets.isNotEmpty) best = (s, entry);
      }
    }
    return best;
  }

  static LoadTarget suggest({
    required Exercise exercise,
    required List<WorkoutSession> sessions,
    required DateTime day,
    required TrainingProfile profile,
    required int repsMin,
    required int repsMax,
    bool lighten = false,
  }) {
    final previous = last(exercise, sessions, day);
    final longBreak = previous != null && daysBetween(previous.$1.day, day) > 21;
    final sets = previous?.$2.sets ?? const <SetEntry>[];

    switch (exercise.measure) {
      case Measure.time:
        final base = const [30, 40, 60][profile.level - 1];
        if (sets.isEmpty) return LoadTarget(seconds: base, note: 'Начни с $base секунд');
        final done = sets.map((s) => s.seconds).reduce((a, b) => a < b ? a : b);
        if (done <= 0) return LoadTarget(seconds: base, note: 'Начни с $base секунд');
        if (lighten || longBreak) {
          return LoadTarget(seconds: done, note: 'Повтори прошлые $done с, без рекордов');
        }
        final next = (done + 5).clamp(10, 180);
        return LoadTarget(seconds: next, note: 'Прошлый раз $done с, сегодня $next с');

      case Measure.reps:
        if (sets.isEmpty) {
          return LoadTarget(reps: repsMin, note: 'Первый раз: оставь 2 повтора в запасе');
        }
        final done = sets.map((s) => s.reps).reduce((a, b) => a < b ? a : b);
        if (lighten || longBreak) {
          final r = done < 1 ? repsMin : done;
          return LoadTarget(reps: r, note: 'Без рекордов, хватит прошлых $r повторов');
        }
        final next = (done + 1).clamp(1, 50);
        return LoadTarget(reps: next, note: 'Прошлый раз минимум $done, сегодня цель $next');

      case Measure.weight:
        final loaded = sets.where((s) => s.weight > 0 && s.reps > 0).toList();
        if (loaded.isEmpty) {
          final factor = const [0.6, 1.0, 1.3][profile.level - 1];
          var w = profile.weightKg * exercise.startRatio * factor;
          // у женщин при том же весе тела сила верха ниже сильнее, чем сила ног;
          // это только осторожный старт, дальше вес идёт по факту
          if (profile.sex == Sex.female) w *= exercise.muscleGroup == 'Ноги' ? 0.75 : 0.6;
          if (lighten) w *= 0.9;
          final weight = round(exercise, w);
          return LoadTarget(
            weight: weight,
            reps: repsMin,
            note: 'Первый раз: попробуй ${formatWeight(weight)} кг и подбери вес под себя',
          );
        }
        final top = loaded.map((s) => s.weight).reduce((a, b) => a > b ? a : b);
        final minReps = loaded
            .where((s) => s.weight == top)
            .map((s) => s.reps)
            .reduce((a, b) => a < b ? a : b);
        final was = 'Прошлый раз ${formatWeight(top)} кг × $minReps';

        if (longBreak) {
          final w = round(exercise, top * 0.9);
          return LoadTarget(
              weight: w, reps: repsMin, note: '$was, но был перерыв: начни с ${formatWeight(w)} кг');
        }
        if (lighten) {
          final w = round(exercise, top * 0.9);
          return LoadTarget(
              weight: w, reps: repsMin, note: '$was, сегодня легче: ${formatWeight(w)} кг');
        }
        if (minReps >= repsMax) {
          final w = top + step(exercise);
          return LoadTarget(
            weight: w,
            reps: repsMin,
            note: '$was, пора добавить ${formatWeight(step(exercise))} кг',
          );
        }
        if (minReps < repsMin - 1) {
          final w = round(exercise, top * 0.95);
          return LoadTarget(
              weight: w, reps: repsMin, note: '$was, маловато повторов: возьми ${formatWeight(w)} кг');
        }
        final reps = (minReps + 1).clamp(repsMin, repsMax);
        return LoadTarget(weight: top, reps: reps, note: '$was, вес тот же, цель $reps');
    }
  }
}
