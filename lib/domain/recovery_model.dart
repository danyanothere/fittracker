import 'dart:math' as math;
import '../models/exercise.dart';
import '../models/training_profile.dart';
import '../models/workout_session.dart';
import '../utils/ru_date.dart';

// Модель восстановления мышц.
//
// Каждый подход добавляет мышце утомление, дальше оно спадает по экспоненте:
//   F(t) = сумма( нагрузка_i * exp(-dt_i / tau) ),   готовность = 1 - F / capacity
// tau подобраны так, чтобы после 8 тяжёлых подходов мышца возвращалась примерно
// к 80% за 48 часов и к 90% за 72 (обычные ориентиры для силовых тренировок).
// Это допущения модели, а не медицинские измерения.
class RecoveryModel {
  RecoveryModel({
    required List<Exercise> exercises,
    required this.sessions,
    this.events = const [],
    this.sport = Sport.none,
    this.pace = const {},
  })  : _byId = {for (final e in exercises) e.id: e},
        _byName = {for (final e in exercises) e.name: e};

  final List<WorkoutSession> sessions;
  final List<SportEvent> events;
  final Sport sport;
  final Map<String, double> pace; // личная скорость восстановления, см. RecoveryLearner
  final Map<int, Exercise> _byId;
  final Map<String, Exercise> _byName;

  static const _tauHours = {
    'Ноги': 36.0, 'Спина': 36.0, 'Грудь': 31.0, 'Плечи': 28.0, 'Руки': 24.0, 'Кор': 20.0,
  };
  static const _capacity = 10.0; // подходов до полного утомления
  static const _setsUnknown = 3; // старые записи без подходов: считаем по 3

  Exercise? find(int id, String name) => _byId[id] ?? _byName[name];

  // какие мышцы и в какой доле грузит упражнение
  static Map<String, double> loadOf(Exercise e) => {
        if (trackedMuscles.contains(e.muscleGroup)) e.muscleGroup: 1.0,
        for (final s in e.secondary.entries)
          if (s.value > 0 && s.key != e.muscleGroup) s.key: s.value,
      };

  // подходы по мышцам за одну тренировку
  Map<String, double> setsOf(WorkoutSession s) {
    final result = <String, double>{};
    void add(Exercise? e, int sets) {
      if (e == null) return;
      loadOf(e).forEach((m, share) => result[m] = (result[m] ?? 0) + share * sets);
    }

    if (s.entries.isNotEmpty) {
      for (final e in s.entries) {
        final known = find(e.exerciseId, e.name);
        if (known != null) {
          add(known, e.sets.length);
        } else if (trackedMuscles.contains(e.muscleGroup)) {
          // своё упражнение удалили: нагрузка в истории остаётся
          result[e.muscleGroup] = (result[e.muscleGroup] ?? 0) + e.sets.length;
        }
      }
    } else {
      for (final name in s.exercises) {
        add(_byName[name], _setsUnknown);
      }
    }
    return result;
  }

  static double _rpeFactor(int? rpe) =>
      rpe == null ? 1.0 : (0.7 + (rpe - 4) * 0.1).clamp(0.7, 1.3);

  // вся нагрузка по мышцам: день и подходы с поправкой на тяжесть
  late final Map<String, List<(DateTime, double)>> _loads = _collect();

  Map<String, List<(DateTime, double)>> _collect() {
    final result = {for (final m in trackedMuscles) m: <(DateTime, double)>[]};
    void add(DateTime day, Map<String, double> load, double factor) =>
        load.forEach((m, sets) => result[m]?.add((day, sets * factor)));
    for (final s in sessions) {
      add(s.day, setsOf(s), _rpeFactor(s.rpe));
    }
    for (final e in events) {
      add(e.day, sport.load, e.loadFactor);
    }
    return result;
  }

  // Готовность одной мышцы. pace 1.2: восстанавливается на 20% дольше обычного.
  double readinessOf(String muscle, DateTime day, {bool includeToday = false, double? pace}) {
    final tau = _tauHours[muscle]! * (pace ?? this.pace[muscle] ?? 1);
    var fatigue = 0.0;
    for (final (loadDay, sets) in _loads[muscle]!) {
      final days = daysBetween(loadDay, day);
      if (days < 0 || (days == 0 && !includeToday) || days > 14) continue;
      fatigue += sets * math.exp(-days * 24 / tau);
    }
    return (1 - fatigue / _capacity).clamp(0.0, 1.0);
  }

  // Готовность мышц 0..1 на начало дня. includeToday: вместе с сегодняшней нагрузкой.
  Map<String, double> readinessAt(DateTime day, {bool includeToday = false}) =>
      {for (final m in trackedMuscles) m: readinessOf(m, day, includeToday: includeToday)};

  // нагрузка за последние days дней, не считая сам день
  double recentLoad(String muscle, DateTime day, int days) {
    var sum = 0.0;
    for (final (loadDay, sets) in _loads[muscle]!) {
      final ago = daysBetween(loadDay, day);
      if (ago >= 1 && ago <= days) sum += sets;
    }
    return sum;
  }

  // подходы на мышцу за 7 дней до day (не включая сам день)
  Map<String, double> weeklySets(DateTime day, {bool includeToday = false}) {
    final result = {for (final m in trackedMuscles) m: 0.0};
    for (final s in sessions) {
      final days = daysBetween(s.day, day);
      if (days < (includeToday ? 0 : 1) || days > (includeToday ? 6 : 7)) continue;
      setsOf(s).forEach((m, n) {
        if (result.containsKey(m)) result[m] = result[m]! + n;
      });
    }
    return result;
  }

  // сколько дней назад мышца работала как основная; null, если никогда
  int? daysSince(String muscle, DateTime day) {
    int? best;
    for (final s in sessions) {
      final days = daysBetween(s.day, day);
      if (days <= 0) continue;
      if ((setsOf(s)[muscle] ?? 0) < 2) continue;
      if (best == null || days < best) best = days;
    }
    return best;
  }

  // Недельная норма подходов на мышцу по уровню. Мелким мышцам меньше:
  // они дополнительно работают в базовых упражнениях.
  static double weeklyTarget(String muscle, TrainingProfile p) {
    final base = const [6.0, 10.0, 14.0][p.level - 1];
    final small = muscle == 'Руки' || muscle == 'Кор' || muscle == 'Плечи';
    return (small ? base * 0.7 : base).roundToDouble();
  }
}
