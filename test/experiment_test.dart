// Опыт для диплома: насколько личный прогноз точнее общей формулы.
// Таблица печатается при запуске: flutter test test/experiment_test.dart
import 'dart:math';
import 'package:fit_track/domain/recovery_learner.dart';
import 'package:fit_track/domain/recovery_model.dart';
import 'package:fit_track/models/forecast.dart';
import 'package:fit_track/models/training_profile.dart';
import 'package:fit_track/models/workout_session.dart';
import 'package:fit_track/utils/ru_date.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'seed.dart';

final _start = DateTime(2026, 11, 2);
const _days = 40;
const _people = 40;
const _noise = 0.1; // доля случайных ответов

// Тренировка ног раз в 2-5 дней, 4-10 подходов, опрос каждое утро.
// pain: болит ли у человека на самом деле. Получает день и модель с нагрузками.
ForecastStats _person(int seed,
    bool Function(int day, RecoveryModel model, List<(int, int)> loads) pain) {
  final random = Random(seed);
  final squat = named('Приседания со штангой');
  final loads = <(int, int)>[];
  for (var d = 0; d < _days; d += 2 + random.nextInt(4)) {
    loads.add((d, 4 + random.nextInt(7)));
  }
  final model = RecoveryModel(exercises: library, sessions: [
    for (final (d, sets) in loads)
      WorkoutSession(id: d + 1, day: addDays(_start, d), durationMin: 50, entries: [
        ExerciseEntry(exerciseId: squat.id, name: squat.name, muscleGroup: 'Ноги',
            sets: List.filled(sets, const SetEntry(weight: 80, reps: 8))),
      ]),
  ]);
  final answers = [
    for (var d = 1; d < _days; d++)
      CheckIn(day: addDays(_start, d), sore: {
        if (pain(d, model, loads) != (random.nextDouble() < _noise)) 'Ноги',
      }),
  ];
  return ForecastStats(RecoveryLearner.learn(model, answers, addDays(_start, _days)).checks);
}

// Человек устроен как наша формула, но восстанавливается с другой скоростью.
bool Function(int, RecoveryModel, List<(int, int)>) _sameModel(double pace) =>
    (d, model, _) =>
        model.readinessOf('Ноги', addDays(_start, d), pace: pace) < RecoveryLearner.soreBelow;

// Боль сначала нарастает и приходит к пику через peak часов. Приложение считает
// иначе, поэтому этот опыт проверяет его на человеке, которого формула не описывает.
bool Function(int, RecoveryModel, List<(int, int)>) _delayed(double peak) => (d, _, loads) {
      var pain = 0.0;
      for (final (day, sets) in loads) {
        if (day >= d) continue;
        final x = (d - day) * 24 / peak;
        pain += sets * x * exp(1 - x) / 10;
      }
      return pain > 1 - RecoveryLearner.soreBelow;
    };

void main() {
  test('личный прогноз против общей формулы на смоделированных людях', () {
    final rows = <String, ({double own, double standard, double never})>{};
    void run(String name, bool Function(int, RecoveryModel, List<(int, int)>) pain) {
      final all = ForecastStats([
        for (var i = 0; i < _people; i++) ..._person(5000 + i, pain).checks,
      ]);
      double part(int n) => n / all.total;
      rows[name] = (
        own: part(all.hits),
        standard: part(all.standardHits),
        never: part(all.neverHits),
      );
    }

    for (final pace in [0.65, 0.8, 1.0, 1.2, 1.4, 1.6]) {
      run('скорость $pace', _sameModel(pace));
    }
    for (final peak in [12.0, 18.0, 24.0]) {
      run('пик боли ${peak.round()} ч', _delayed(peak));
    }

    String p(double v) => '${(v * 100).round()}%'.padLeft(5);
    debugPrint('${'человек'.padRight(18)} лично общая «не болит»');
    rows.forEach((name, r) =>
        debugPrint('${name.padRight(18)}${p(r.own)} ${p(r.standard)} ${p(r.never)}'));

    for (final name in ['скорость 0.65', 'скорость 1.4', 'скорость 1.6', 'пик боли 18 ч', 'пик боли 24 ч']) {
      expect(rows[name]!.own - rows[name]!.standard, greaterThan(0.05), reason: name);
    }
    // цена обучения для обычного человека: немного точности из-за случайных ответов
    expect(rows['скорость 1.0']!.standard - rows['скорость 1.0']!.own, lessThan(0.07));
  });
}
