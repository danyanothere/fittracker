import 'dart:math';
import 'package:fit_track/domain/recovery_learner.dart';
import 'package:fit_track/domain/recovery_model.dart';
import 'package:fit_track/models/training_profile.dart';
import 'package:fit_track/models/workout_session.dart';
import 'package:fit_track/utils/ru_date.dart';
import 'package:flutter_test/flutter_test.dart';
import 'seed.dart';

final start = DateTime(2026, 11, 2);

// Ноги каждые 4 дня, опрос каждое утро. Человек с известной скоростью отвечает
// по той же модели, с шумом: проверяем, что обучение её находит.
(RecoveryModel, List<CheckIn>) person(double pace, {int days = 40, int seed = 1, double noise = 0.1}) {
  final squat = named('Приседания со штангой');
  final model = RecoveryModel(exercises: library, sessions: [
    for (var d = 0; d < days; d += 4)
      WorkoutSession(id: d + 1, day: addDays(start, d), durationMin: 50, entries: [
        ExerciseEntry(exerciseId: squat.id, name: squat.name, muscleGroup: 'Ноги',
            sets: List.filled(8, const SetEntry(weight: 80, reps: 8))),
      ]),
  ]);
  final random = Random(seed);
  return (model, [
    for (var d = 1; d < days; d++)
      () {
        final truth = model.readinessOf('Ноги', addDays(start, d), pace: pace) < RecoveryLearner.soreBelow;
        final sore = random.nextDouble() < noise ? !truth : truth;
        return CheckIn(day: addDays(start, d), sore: {if (sore) 'Ноги'});
      }(),
  ]);
}

LearningResult learn((RecoveryModel, List<CheckIn>) p, [List<CheckIn>? checks]) =>
    RecoveryLearner.learn(p.$1, checks ?? p.$2, addDays(start, 60));

void main() {
  test('без ответов ничего не выдумывает', () {
    final r = learn(person(1.5), []);
    expect(r.pace, isEmpty);
    expect(r.checks, isEmpty);
  });

  test('двух ответов мало, чтобы менять прогноз', () {
    final p = person(1.6);
    expect(learn(p, p.$2.take(2).toList()).pace, isEmpty);
  });

  test('находит медленное и быстрое восстановление, обычное не трогает', () {
    for (var seed = 1; seed <= 5; seed++) {
      expect(learn(person(1.6, seed: seed)).pace['Ноги'], greaterThan(1.2));
      expect(learn(person(0.65, seed: seed)).pace['Ноги'], lessThan(1));
      expect(learn(person(1.0, seed: seed)).pace['Ноги'], closeTo(1, 0.25));
    }
  });

  // доля совпадений по ногам в среднем на 40 смоделированных людях
  (double, double) accuracy(double pace, double noise) {
    var own = 0, standard = 0, total = 0;
    for (var seed = 1; seed <= 40; seed++) {
      final legs = learn(person(pace, seed: seed, noise: noise)).checks.where((c) => c.muscle == 'Ноги');
      own += legs.where((c) => c.hit).length;
      standard += legs.where((c) => c.standardHit).length;
      total += legs.length;
    }
    return (own / total, standard / total);
  }

  test('у быстрых и медленных людей личный прогноз точнее, обычным не вредит', () {
    for (final pace in [0.65, 1.4, 1.6]) {
      final (own, standard) = accuracy(pace, 0.1);
      expect(own - standard, greaterThan(0.05), reason: 'скорость $pace');
    }
    for (final pace in [0.8, 1.0, 1.2]) {
      final (own, standard) = accuracy(pace, 0.2);
      expect(own - standard, greaterThan(-0.02), reason: 'скорость $pace');
    }
  });

  test('прогноз на день не подглядывает в будущие ответы', () {
    final p = person(1.6);
    final part = learn(p, p.$2.take(15).toList()).checks;
    final whole = learn(p).checks;
    for (var i = 0; i < part.length; i++) {
      expect(whole[i].readiness, part[i].readiness);
    }
  });

  test('мышцу без нагрузки не оценивает', () {
    expect(learn(person(1.6)).answers.keys, isNot(contains('Грудь')));
  });
}
