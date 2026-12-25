// Демо-аккаунт для показа: 35 дней СМОДЕЛИРОВАННЫХ данных до вчерашнего дня.
// Сегодняшний опрос и тренировка остаются свободными, их проходят на показе.
//
//   cd server
//   dart run bin/demo.dart
//
// Повторный запуск пересоздаёт данные к текущей дате. Меняются записи только
// демо-аккаунта. Это не проверка на людях: ответы даёт программа по той же
// модели восстановления, плюс 10% случайных ошибок.

// ignore_for_file: avoid_relative_lib_imports
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:server/auth.dart';
import 'package:server/db.dart';

import '../../lib/domain/daily_planner.dart';
import '../../lib/domain/recovery_learner.dart';
import '../../lib/domain/recovery_model.dart';
import '../../lib/models/exercise.dart';
import '../../lib/models/forecast.dart';
import '../../lib/models/training_profile.dart';
import '../../lib/models/workout_session.dart';
import '../../lib/utils/ru_date.dart';

// домен .test зарезервирован: такой почты ни у кого нет, приложение узнаёт по нему демо
const email = 'demo@fittrack.test';
const password = 'fittrack2026';
const days = 35;
const mark = 'Демо: смоделированные данные';

// «настоящая» скорость этого человека; приложение её не знает и должно найти
const truePace = {
  'Ноги': 1.5, 'Спина': 1.0, 'Грудь': 1.3, 'Плечи': 1.0, 'Руки': 0.8, 'Кор': 1.0,
};
const noise = 0.1;

const profile = TrainingProfile(
  goal: Goal.muscle,
  equipment: EquipmentSet.gym,
  sport: Sport.football,
  level: 2,
  daysPerWeek: 4,
  heightCm: 180,
  birthYear: 2004,
  weightKg: 76,
);

void main() {
  if (!File('app.db').existsSync()) {
    stderr.writeln('Запусти из папки server: там лежит app.db');
    exit(1);
  }
  initDb('app.db');
  db.execute('PRAGMA busy_timeout = 5000'); // сервер может работать в это же время
  db.execute('BEGIN IMMEDIATE');
  try {
    final result = _fill();
    db.execute('COMMIT');
    print(result);
  } catch (_) {
    db.execute('ROLLBACK');
    rethrow;
  }
}

int _user() {
  final rows = db.select('SELECT id FROM users WHERE email = ?', [email]);
  if (rows.isEmpty) {
    db.execute('INSERT INTO users (email, password_hash, name, created_at) VALUES (?, ?, ?, ?)',
        [email, hashPassword(password), 'Демо-данные', nowIso()]);
    return db.lastInsertRowId;
  }
  final id = rows.first['id'] as int;
  for (final table in [
    'workout_sessions', 'checkins', 'forecasts', 'sport_events', 'measurements', 'profiles',
  ]) {
    db.execute('DELETE FROM $table WHERE user_id = ?', [id]);
  }
  db.execute('UPDATE users SET password_hash = ?, name = ? WHERE id = ?',
      [hashPassword(password), 'Демо-данные', id]);
  return id;
}

String _fill() {
  final user = _user();
  final random = Random(1); // выбран заранее, а не подобран под красивый результат
  final today = dayOf(DateTime.now());
  final library = [
    for (final r in db.select('SELECT * FROM exercises WHERE user_id IS NULL ORDER BY id'))
      Exercise.fromJson({
        'id': r['id'],
        'name': r['name'],
        'muscleGroup': r['muscle_group'],
        'equipment': r['equipment'],
        'level': r['level'],
        'secondary': jsonDecode(r['secondary'] as String),
        'measure': r['measure'],
        'compound': r['compound'] == 1,
        'startRatio': r['start_ratio'],
      }),
  ];
  db.execute('INSERT INTO profiles (user_id, data) VALUES (?, ?)',
      [user, jsonEncode(profile.toJson())]);

  // матч каждую субботу, один впереди
  final events = <SportEvent>[];
  for (var d = -days; d <= 7; d++) {
    final day = addDays(today, d);
    if (day.weekday != DateTime.saturday || d == 0) continue;
    db.execute(
        'INSERT INTO sport_events (user_id, day, kind, title, intensity) VALUES (?, ?, ?, ?, ?)',
        [user, isoDay(day), 'match', 'Матч (демо)', 2]);
    events.add(SportEvent(id: db.lastInsertRowId, day: day, isMatch: true, title: 'Матч (демо)'));
  }

  final sessions = <WorkoutSession>[];
  final checkIns = <CheckIn>[];
  final forecasts = <DayForecast>[];
  for (var d = -days; d < 0; d++) {
    final day = addDays(today, d);
    final base = RecoveryModel(
        exercises: library, sessions: sessions, events: events, sport: profile.sport);
    final loaded = [
      for (final m in trackedMuscles)
        if (RecoveryLearner.loaded(base, m, day)) m,
    ];

    // утро: сначала прогноз по тому, что уже известно, и только потом ответ
    final pace = RecoveryLearner.learn(base, checkIns, day).pace;
    final sore = {
      for (final m in loaded)
        if ((base.readinessOf(m, day, pace: truePace[m]) < RecoveryLearner.soreBelow) !=
            (random.nextDouble() < noise))
          m,
    };
    if (loaded.isNotEmpty) {
      final forecast = DayForecast(
        day: day,
        madeAt: day.add(const Duration(hours: 8)),
        muscles: {
          for (final m in loaded)
            m: MuscleForecast(
              own: base.readinessOf(m, day, pace: pace[m] ?? 1),
              standard: base.readinessOf(m, day, pace: 1),
              pace: pace[m] ?? 1,
              telling: RecoveryLearner.telling(base, m, day),
            ),
        },
        answer: sore,
      );
      forecasts.add(forecast);
      db.execute(
          'INSERT INTO forecasts (user_id, day, made_at, received_at, muscles, answer) '
          'VALUES (?, ?, ?, ?, ?, ?)',
          [
            user, isoDay(day), forecast.madeAt.toUtc().toIso8601String(), nowIso(),
            jsonEncode(forecast.toJson()['muscles']), jsonEncode(sore.toList()),
          ]);
    }
    final check = CheckIn(
        day: day, sleep: 3 + random.nextInt(3), energy: 3 + random.nextInt(3), sore: sore, minutes: 60);
    checkIns.add(check);
    db.execute(
        'INSERT INTO checkins (user_id, day, sleep, energy, sore, minutes) VALUES (?, ?, ?, ?, ?, ?)',
        [user, isoDay(day), check.sleep, check.energy, jsonEncode(sore.toList()), check.minutes]);

    // день: тренировка по плану, который приложение составило бы этому человеку
    final plan = DailyPlanner(
      exercises: library,
      profile: profile,
      sessions: sessions,
      events: events,
      checkIn: check,
      pace: RecoveryLearner.learn(base, checkIns, day).pace,
    ).plan(day);
    if (plan.type != PlanType.strength || random.nextDouble() < 0.1) continue; // иногда пропускает
    final session = WorkoutSession(
      id: sessions.length + 1,
      day: day,
      durationMin: plan.minutes + random.nextInt(9),
      notes: mark,
      rpe: 6 + random.nextInt(3),
      source: 'daily',
      entries: [
        for (final i in plan.items)
          ExerciseEntry(
            exerciseId: i.exercise.id,
            name: i.exercise.name,
            muscleGroup: i.exercise.muscleGroup,
            sets: [
              for (var n = 0; n < i.sets; n++)
                SetEntry(
                  weight: i.target.weight,
                  // к последнему подходу иногда не хватает одного повтора
                  reps: max(0, i.target.reps - (n == i.sets - 1 && random.nextInt(4) == 0 ? 1 : 0)),
                  seconds: i.target.seconds,
                ),
            ],
          ),
      ],
    );
    sessions.insert(0, session); // новые сверху, как в приложении
    db.execute(
        'INSERT INTO workout_sessions (user_id, date, day, exercises, entries, duration_min, '
        'notes, rpe, source, client_id, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          user, isoDay(day), isoDay(day), jsonEncode(session.exercises),
          jsonEncode([for (final e in session.entries) e.toJson()]), session.durationMin,
          mark, session.rpe, session.source, 'demo-${isoDay(day)}', nowIso(),
        ]);
  }

  for (var week = 5; week >= 0; week--) {
    db.execute('INSERT INTO measurements (user_id, day, weight, waist) VALUES (?, ?, ?, ?)', [
      user, isoDay(addDays(today, -7 * week - 1)),
      76 + (5 - week) * 0.3, 82 - (5 - week) * 0.2,
    ]);
  }

  final stats = ForecastStats([
    for (final f in forecasts)
      for (final c in f.checks)
        if (c.telling) c,
  ]);
  final learned = RecoveryLearner.learn(
      RecoveryModel(exercises: library, sessions: sessions, events: events, sport: profile.sport),
      checkIns, today).pace;
  return '''
Демо-аккаунт готов: ${sessions.length} тренировок, ${checkIns.length} опросов.
Прогноз совпал: личный ${stats.hits}, общий ${stats.standardHits} из ${stats.total}.
Скорость, заложенная / найденная:
${[for (final m in trackedMuscles) '  $m: ${truePace[m]} / ${learned[m]?.toStringAsFixed(2) ?? 'мало ответов'}'].join('\n')}
Вход: $email, пароль $password''';
}
