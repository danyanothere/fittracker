import 'dart:math';
import 'package:fit_track/domain/daily_planner.dart';
import 'package:fit_track/domain/progression.dart';
import 'package:fit_track/domain/recovery_model.dart';
import 'package:fit_track/models/exercise.dart';
import 'package:fit_track/models/training_profile.dart';
import 'package:fit_track/models/workout_session.dart';
import 'package:fit_track/utils/ru_date.dart';
import 'package:flutter_test/flutter_test.dart';
import 'seed.dart';

final wednesday = DateTime(2026, 12, 23);

WorkoutSession workout(DateTime day, String name,
        {int sets = 4, double weight = 0, int reps = 10, int? rpe}) =>
    WorkoutSession(id: 1, day: day, durationMin: 40, rpe: rpe, entries: [
      ExerciseEntry(
        exerciseId: named(name).id,
        name: name,
        muscleGroup: named(name).muscleGroup,
        sets: List.filled(sets, SetEntry(weight: weight, reps: reps)),
      ),
    ]);

const gym = TrainingProfile(
  goal: Goal.muscle, equipment: EquipmentSet.gym, sport: Sport.football,
  level: 2, daysPerWeek: 4, weightKg: 76,
);

DailyPlanner planner({
  TrainingProfile profile = gym,
  List<WorkoutSession> sessions = const [],
  List<SportEvent> events = const [],
  CheckIn? checkIn,
}) =>
    DailyPlanner(exercises: library, profile: profile, sessions: sessions, events: events, checkIn: checkIn);

void main() {
  group('восстановление', () {
    test('8 подходов на ноги: около 80% через 2 дня, около 90% через 3', () {
      final m = RecoveryModel(
        exercises: library,
        sessions: [workout(wednesday, 'Жим ногами в тренажёре', sets: 8)],
      );
      double at(int d) => m.readinessAt(addDays(wednesday, d), includeToday: true)['Ноги']!;
      expect(at(0), closeTo(0.2, 0.01));
      expect(at(2), closeTo(0.79, 0.02));
      expect(at(3), closeTo(0.89, 0.02));
      expect(m.readinessAt(addDays(wednesday, 1))['Грудь'], 1.0);
    });

    test('матч утомляет ноги, хотя силовой не было', () {
      final m = RecoveryModel(exercises: library, sessions: const [], sport: Sport.football, events: [
        SportEvent(id: 1, day: wednesday, isMatch: true),
      ]);
      expect(m.readinessAt(addDays(wednesday, 1))['Ноги']!, lessThan(0.7));
    });

    test('старые записи без подходов тоже учитываются', () {
      final m = RecoveryModel(exercises: library, sessions: [
        WorkoutSession(id: 1, day: wednesday, exercises: ['Становая тяга'], durationMin: 30),
      ]);
      expect(m.readinessAt(addDays(wednesday, 1))['Спина']!, lessThan(1));
    });
  });

  group('план дня', () {
    test('новичку без истории даёт силовую и объясняет выбор', () {
      final p = planner().plan(wednesday);
      expect(p.type, PlanType.strength);
      expect(p.items, isNotEmpty);
      expect(p.reasons, isNotEmpty);
    });

    test('одинаковые данные дают одинаковый план', () {
      ids(DailyPlan p) => p.items.map((i) => i.exercise.id).toList();
      expect(ids(planner().plan(wednesday)), ids(planner().plan(wednesday)));
      expect(ids(planner().plan(wednesday, variant: 1)),
          isNot(ids(planner().plan(wednesday))));
    });

    test('перед матчем ноги не нагружаются', () {
      final p = planner(events: [
        SportEvent(id: 1, day: addDays(wednesday, 1), isMatch: true, title: 'Игра'),
      ]).plan(wednesday);
      expect(p.type, PlanType.strength);
      for (final i in p.items) {
        expect(RecoveryModel.loadOf(i.exercise)['Ноги'] ?? 0, lessThan(0.4), reason: i.exercise.name);
      }
      expect(p.reasons.any((r) => r.text.contains('Игра')), isTrue);
    });

    test('на следующий день после матча ноги отдыхают', () {
      final p = planner(events: [
        SportEvent(id: 1, day: addDays(wednesday, -1), isMatch: true, title: 'Игра'),
      ]).plan(wednesday);
      expect(p.focus, isNot(contains('Ноги')));
      expect(p.reasons.any((r) => r.text.contains('ещё восстанавливаются')), isTrue);
    });

    test('в день матча только разминка', () {
      final p = planner(events: [SportEvent(id: 1, day: wednesday, isMatch: true)]).plan(wednesday);
      expect(p.type, PlanType.match);
      expect(p.items.every((i) => i.exercise.isMobility), isTrue);
    });

    test('цель недели выполнена: восстановление, но можно настоять', () {
      final sunday = DateTime(2026, 12, 27);
      final s = [for (final d in [21, 23, 24, 26]) workout(DateTime(2026, 12, d), 'Планка')];
      expect(planner(sessions: s).plan(sunday).type, PlanType.recovery);
      expect(planner(sessions: s).plan(sunday, force: true).type, PlanType.strength);
    });

    test('плохой сон и нет сил: отдых', () {
      final p = planner(checkIn: CheckIn(day: wednesday, sleep: 1, energy: 2)).plan(wednesday);
      expect(p.type, PlanType.recovery);
    });

    test('в прогнозе одна мышца не работает два дня подряд', () {
      for (var days = 1; days <= 7; days++) {
        final week = planner(
          profile: TrainingProfile(
              goal: Goal.muscle, equipment: EquipmentSet.gym, level: 2, daysPerWeek: days),
        ).forecast(wednesday);
        for (var i = 1; i < week.length; i++) {
          if (week[i].type != PlanType.strength || week[i - 1].type != PlanType.strength) continue;
          expect(week[i].focus.toSet().intersection(week[i - 1].focus.toSet()), isEmpty,
              reason: '$days: ${week.map((p) => p.title)}');
        }
      }
    });

    test('больная мышца не попадает в план', () {
      final p = planner(checkIn: CheckIn(day: wednesday, sore: {'Грудь'})).plan(wednesday);
      expect(p.focus, isNot(contains('Грудь')));
    });
  });

  test('на любых данных план соблюдает ограничения', () {
    final r = Random(7);
    for (var n = 0; n < 3000; n++) {
      final profile = TrainingProfile(
        goal: Goal.values[r.nextInt(5)],
        equipment: EquipmentSet.values[r.nextInt(3)],
        sport: Sport.values[r.nextInt(Sport.values.length)],
        level: 1 + r.nextInt(3),
        daysPerWeek: 1 + r.nextInt(7),
        weightKg: 45 + r.nextInt(80).toDouble(),
      );
      final day = addDays(DateTime(2026, 1, 1), r.nextInt(700));
      final sessions = [
        for (var i = 0; i < r.nextInt(12); i++)
          workout(addDays(day, -r.nextInt(20)), library[r.nextInt(library.length)].name,
              sets: 1 + r.nextInt(6), weight: r.nextInt(100).toDouble(), reps: r.nextInt(20)),
      ];
      final events = [
        for (var i = 0; i < r.nextInt(4); i++)
          SportEvent(id: i, day: addDays(day, r.nextInt(6) - 3), isMatch: r.nextBool()),
      ];
      final check = r.nextBool()
          ? null
          : CheckIn(
              day: day,
              sleep: 1 + r.nextInt(5),
              energy: 1 + r.nextInt(5),
              sore: {if (r.nextBool()) trackedMuscles[r.nextInt(6)]},
              minutes: const [20, 30, 45, 60, 90][r.nextInt(5)],
            );
      final pl = planner(profile: profile, sessions: sessions, events: events, checkIn: check);
      final p = pl.plan(day, variant: r.nextInt(3), force: r.nextInt(4) == 0);
      final info = '$n ${profile.toJson()} ${check?.toJson()} ${p.title} ${p.items.map((i) => i.summary)}';

      expect(p.items, isNotEmpty, reason: info);
      expect(p.reasons, isNotEmpty, reason: info);
      expect(p.items.map((i) => i.exercise.id).toSet().length, p.items.length, reason: info);
      final protect = events.any((e) =>
          (e.isMatch && daysBetween(day, e.day) == 1) || daysBetween(day, e.day) == 0);
      for (final i in p.items) {
        expect(i.sets, inInclusiveRange(1, 5), reason: info);
        if (i.exercise.isMobility) continue;
        expect(profile.equipment.allows(i.exercise.equipment), isTrue, reason: info);
        expect(i.exercise.level, lessThanOrEqualTo(profile.level), reason: info);
        if (i.exercise.measure == Measure.weight) expect(i.target.weight, greaterThan(0), reason: info);
        if (i.exercise.measure != Measure.time) expect(i.target.reps, greaterThan(0), reason: info);
        RecoveryModel.loadOf(i.exercise).forEach((m, share) {
          if (share < 0.4) return;
          expect(check?.sore.contains(m) ?? false, isFalse, reason: info);
          if (protect) expect(profile.sport.keyMuscles.contains(m), isFalse, reason: info);
        });
      }
      if (p.type == PlanType.strength && p.items.length > 1) {
        expect(p.minutes, lessThanOrEqualTo((check?.minutes ?? 45) + 1), reason: info);
      }
      expect(pl.forecast(day).length, 7);
    }
  });

  group('прогрессия', () {
    LoadTarget next(double w, int reps, {bool lighten = false, int ago = 4}) => Progression.suggest(
          exercise: named('Жим штанги лёжа'),
          sessions: [workout(addDays(wednesday, -ago), 'Жим штанги лёжа', weight: w, reps: reps)],
          day: wednesday, profile: gym, repsMin: 8, repsMax: 12, lighten: lighten,
        );

    test('верх диапазона: добавляем вес', () => expect(next(50, 12).weight, 52.5));
    test('середина: тот же вес, на повтор больше', () {
      expect(next(50, 9).weight, 50);
      expect(next(50, 9).reps, 10);
    });
    test('недобор: вес ниже', () => expect(next(50, 5).weight, 47.5));
    test('лёгкий день: минус 10%', () => expect(next(50, 12, lighten: true).weight, 45));
    test('долгий перерыв: минус 10%', () => expect(next(50, 12, ago: 40).weight, 45));
  });

  test('даты: старый и новый формат, перевод часов', () {
    expect(parseDay('23 октября 2026'), DateTime(2026, 10, 23));
    expect(parseDay('2026-10-23'), DateTime(2026, 10, 23));
    expect(parseDay('23.10.2026'), DateTime(2026, 10, 23));
    expect(parseDay('вчера'), isNull);
    expect(daysBetween(DateTime(2026, 10, 24), DateTime(2026, 10, 26)), 2);
    expect(plural(21, 'день', 'дня', 'дней'), '21 день');
    expect(plural(12, 'день', 'дня', 'дней'), '12 дней');
  });
}
