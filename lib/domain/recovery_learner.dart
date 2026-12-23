import 'dart:math' as math;
import '../models/exercise.dart';
import '../models/training_profile.dart';
import '../utils/ru_date.dart';
import 'daily_planner.dart';
import 'recovery_model.dart';

// Один ответ человека против прогноза, сделанного до этого ответа.
class ForecastCheck {
  final DateTime day;
  final String muscle;
  final double readiness; // личный прогноз готовности
  final bool expectedSore; // личный прогноз
  final bool standardSore; // прогноз по общей формуле
  final bool sore; // что ответил человек
  final bool telling; // мог ли ответ чему-то научить
  const ForecastCheck({
    required this.day,
    required this.muscle,
    required this.readiness,
    required this.expectedSore,
    required this.standardSore,
    required this.sore,
    this.telling = true,
  });
  bool get hit => expectedSore == sore;
  bool get standardHit => standardSore == sore;
}

class LearningResult {
  final Map<String, double> pace; // множитель времени восстановления, 1.0: как у всех
  final Map<String, int> answers; // сколько ответов накоплено по мышце
  final List<ForecastCheck> checks; // от старых к новым
  const LearningResult({this.pace = const {}, this.answers = const {}, this.checks = const []});

  int get hits => checks.where((c) => c.hit).length;
  int get standardHits => checks.where((c) => c.standardHit).length;

  // на сколько процентов дольше (+) или быстрее (-) обычного
  int percent(String muscle) => (((pace[muscle] ?? 1) - 1) * 100).round();
}

// Личная скорость восстановления.
//
// Общая формула одинакова для всех, а люди восстанавливаются по-разному. Утренний
// ответ «что болит» сравнивается с прогнозом, и для каждой мышцы подбирается
// множитель времени восстановления (байесовская оценка по сетке):
//   P(болит | готовность r) = 0.1 + 0.8 / (1 + exp((r - 0.7) / 0.07))
//   априори ln(множитель) ~ N(0, 0.25): без данных все восстанавливаются одинаково,
//   и один случайный ответ не ломает прогноз.
// Точность считается честно: прогноз на день использует только ответы до этого дня.
// Допущение: болезненность мышц лишь косвенно говорит о восстановлении.
class RecoveryLearner {
  static const soreBelow = (DailyPlanner.minReadiness + DailyPlanner.readyAt) / 2;
  static const minAnswers = 3; // раньше личный множитель не применяется
  static const _slope = 0.07;
  static const _priorSd = 0.25;
  static const _slip = 0.1; // доля случайных ответов: промахнулся, забыл, болит не от нагрузки
  static const _minLoad = 3.0; // меньше подходов: боль скорее не от тренировки
  static const _window = 4; // дней после нагрузки

  static final List<double> _grid = [for (var i = 0; i <= 24; i++) 0.6 + i * 0.05];
  static final int _one = _grid.indexWhere((k) => (k - 1).abs() < 0.001);

  // Мышцу недавно нагружали: есть что прогнозировать.
  static bool loaded(RecoveryModel base, String muscle, DateTime day) =>
      base.recentLoad(muscle, day, _window) >= _minLoad;

  // Если мышца должна болеть (или не болеть) при любой скорости, ответ ничему
  // не учит, а точность завышает.
  static bool telling(RecoveryModel base, String muscle, DateTime day) =>
      base.readinessOf(muscle, day, pace: _grid.first) >= soreBelow &&
      base.readinessOf(muscle, day, pace: _grid.last) < soreBelow;

  static LearningResult learn(RecoveryModel base, List<CheckIn> checkIns, DateTime today) {
    final days = [
      for (final c in checkIns)
        if (daysBetween(c.day, today) >= 0) c,
    ]..sort((a, b) => a.day.compareTo(b.day));

    final score = {
      for (final m in trackedMuscles)
        m: [for (final k in _grid) -math.pow(math.log(k) / _priorSd, 2) / 2],
    };
    final answers = <String, int>{};
    final checks = <ForecastCheck>[];

    for (final c in days) {
      for (final m in trackedMuscles) {
        if (!loaded(base, m, c.day) || !telling(base, m, c.day)) continue;
        final byPace = [for (final k in _grid) base.readinessOf(m, c.day, pace: k)];
        final sore = c.sore.contains(m);
        final best = _best(score[m]!, answers[m] ?? 0);
        checks.add(ForecastCheck(
          day: c.day,
          muscle: m,
          readiness: byPace[best],
          expectedSore: byPace[best] < soreBelow,
          standardSore: byPace[_one] < soreBelow,
          sore: sore,
        ));
        // только теперь ответ попадает в обучение
        answers[m] = (answers[m] ?? 0) + 1;
        for (var i = 0; i < _grid.length; i++) {
          final x = (byPace[i] - soreBelow) / _slope;
          final match = 1 / (1 + math.exp(sore ? x : -x));
          score[m]![i] += math.log(_slip + (1 - 2 * _slip) * match);
        }
      }
    }
    return LearningResult(
      pace: {
        for (final m in answers.keys)
          if (answers[m]! >= minAnswers) m: _grid[_best(score[m]!, answers[m]!)],
      },
      answers: answers,
      checks: checks,
    );
  }

  static int _best(List<double> score, int answers) {
    if (answers < minAnswers) return _one;
    var best = _one;
    for (var i = 0; i < score.length; i++) {
      if (score[i] > score[best] + 1e-9) best = i;
    }
    return best;
  }
}
