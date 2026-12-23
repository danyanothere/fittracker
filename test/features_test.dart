import 'package:fit_track/data/sleep_source.dart';
import 'package:fit_track/domain/recovery_model.dart';
import 'package:fit_track/models/measurement.dart';
import 'package:fit_track/models/workout_session.dart';
import 'package:fit_track/models/training_profile.dart';
import 'package:fit_track/theme.dart';
import 'package:fit_track/widgets/checkin_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'seed.dart';

class _Watch extends SleepSource {
  @override
  Future<Duration?> lastNight(DateTime day) async => const Duration(hours: 5);
}

void main() {
  for (final (name, old, expected) in [
    ('новый опрос берёт сон с часов', null, 2),
    ('свой ответ часы не меняют', 5, 5),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final day = DateTime(2026, 12, 23);
      CheckIn? answer;
      await tester.pumpWidget(ChangeNotifierProvider<SleepSource>(
        create: (_) => _Watch(),
        child: MaterialApp(
          theme: buildTheme(Brightness.dark),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => answer = await showCheckInSheet(
                  context, day, old == null ? null : CheckIn(day: day, sleep: old)),
              child: const Text('опрос'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('опрос'));
      await tester.pumpAndSettle();
      expect(find.text('По данным часов: 5 ч 0 мин'), findsOneWidget);
      await tester.tap(find.text('Обновить план'));
      await tester.pumpAndSettle();
      expect(answer!.sleep, expected);
    });
  }

  DateTime at(int day, int hour, [int minute = 0]) => DateTime(2026, 12, day, hour, minute);

  test('сон: часы и телефон записали одну ночь, считается один раз', () {
    final d = slept([(at(22, 23), at(23, 7)), (at(22, 23, 30), at(23, 7, 30))], const []);
    expect(d, const Duration(hours: 8, minutes: 30));
  });

  test('сон: пробуждения вычитаются, пустая ночь даёт null', () {
    expect(slept([(at(22, 23), at(23, 7))], [(at(23, 3), at(23, 3, 40))]),
        const Duration(hours: 7, minutes: 20));
    expect(slept(const [], const []), isNull);
  });

  test('оценка сна растёт вместе с часами', () {
    expect([3, 5, 6, 7, 8].map((h) => sleepScore(Duration(hours: h))), [1, 2, 3, 4, 5]);
  });

  test('ночь начинается вечером накануне, даже первого числа', () {
    expect(nightOf(DateTime(2027, 1, 1)).$1, DateTime(2026, 12, 31, 18));
  });

  test('график замеров: по порядку и только дни, где мерили', () {
    final items = [
      Measurement(at(23, 0), const {BodyMetric.weight: 79}),
      Measurement(at(20, 0), const {BodyMetric.weight: 80.5, BodyMetric.waist: 85}),
    ];
    expect(metricPoints(items, BodyMetric.weight).map((p) => p.$2), [80.5, 79]);
    expect(metricPoints(items, BodyMetric.waist), hasLength(1));
    expect(Measurement.fromJson(items.last.toJson()).values, items.last.values);
  });

  test('своё упражнение удалили, а мышца всё равно считается уставшей', () {
    final model = RecoveryModel(exercises: library, sessions: [
      WorkoutSession(id: 1, day: at(22, 0), durationMin: 40, entries: [
        ExerciseEntry(exerciseId: 9999, name: 'Моя тяга', muscleGroup: 'Спина',
            sets: List.filled(8, const SetEntry(weight: 60, reps: 8))),
      ]),
    ]);
    expect(model.readinessAt(at(23, 0))['Спина']!, lessThan(1));
  });

  test('в базе не меньше 150 упражнений и названия не повторяются', () {
    expect(library.length, greaterThanOrEqualTo(150));
    expect(library.map((e) => e.name.toLowerCase()).toSet(), hasLength(library.length));
  });
}
