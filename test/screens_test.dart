import 'package:fit_track/data/api_client.dart';
import 'package:fit_track/data/http_exercise_repository.dart';
import 'package:fit_track/data/http_session_repository.dart';
import 'package:fit_track/data/local_store.dart';
import 'package:fit_track/data/profile_repository.dart';
import 'package:fit_track/data/reminders.dart';
import 'package:fit_track/data/result.dart';
import 'package:fit_track/data/token_store.dart';
import 'package:fit_track/domain/daily_planner.dart';
import 'package:fit_track/models/catalog_model.dart';
import 'package:fit_track/models/diary_model.dart';
import 'package:fit_track/models/profile_model.dart';
import 'package:fit_track/models/today_model.dart';
import 'package:fit_track/models/training_profile.dart';
import 'package:fit_track/models/workout_model.dart';
import 'package:fit_track/models/workout_session.dart';
import 'package:fit_track/screens/learning_screen.dart';
import 'package:fit_track/screens/new_exercise_screen.dart';
import 'package:fit_track/screens/readiness_screen.dart';
import 'package:fit_track/screens/reset_password_screen.dart';
import 'package:fit_track/screens/stats_screen.dart';
import 'package:fit_track/screens/week_screen.dart';
import 'package:fit_track/screens/today_screen.dart';
import 'package:fit_track/screens/workout_screen.dart';
import 'package:fit_track/theme.dart';
import 'dart:ui' as ui;
import 'package:fit_track/widgets/avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'offline_test.dart' show FakeServer, tokenOf;
import 'seed.dart';

class _Profiles extends ProfileRepository {
  _Profiles(super.api, super.store);
  @override
  Future<Result<Account>> fetchAccount() async => const Ok((
        name: 'Тест', email: 't@t.md', avatar: null,
        profile: TrainingProfile(goal: Goal.muscle, equipment: EquipmentSet.gym, level: 2),
      ));
  @override
  Future<Result<List<SportEvent>>> fetchEvents() async => const Ok([]);
  @override
  Future<List<CheckIn>> fetchCheckIns() async => [];
}

void main() {
  late CatalogModel catalog;
  late DiaryModel diary;
  late ProfileModel profile;
  late TodayModel today;
  late WorkoutModel workout;

  // понедельник: первая тренировка недели, план точно силовой
  final monday = DateTime(2026, 12, 21, 10);

  Future<void> setUpModels() async {
    SharedPreferences.setMockInitialValues({});
    final tokens = TokenStore();
    await tokens.save(tokenOf(1));
    final store = LocalStore(tokens);
    final api = ApiClient('http://x', tokens, client: FakeServer().client);
    catalog = CatalogModel(HttpExerciseRepository(api, store));
    diary = DiaryModel(HttpSessionRepository(api, store));
    profile = ProfileModel(_Profiles(api, store));
    today = TodayModel(
        catalog: catalog, diary: diary, profile: profile, store: store, clock: () => monday);
    workout = WorkoutModel(store);
    await Future.wait([catalog.loadLibrary(), diary.load(), profile.load(), today.restore()]);
  }

  Widget app(Widget screen) => MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: catalog),
          ChangeNotifierProvider.value(value: diary),
          ChangeNotifierProvider.value(value: profile),
          ChangeNotifierProvider.value(value: today),
          ChangeNotifierProvider.value(value: workout),
        ],
        child: MaterialApp(theme: buildTheme(Brightness.dark), home: screen),
      );

  testWidgets('экран «Сегодня» показывает план и причины на узком телефоне', (tester) async {
    tester.view.physicalSize = const Size(340, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(setUpModels);
    await tester.pumpWidget(app(const TodayScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Тренировка дня'), findsOneWidget);
    expect(find.text('Почему такой план'), findsOneWidget);
    expect(find.text('ПЛАН НА 7 ДНЕЙ'), findsOneWidget);
    expect(find.text('Макс'), findsOneWidget);
    expect(tester.takeException(), isNull); // нет переполнений
  });

  testWidgets('новичок: сначала самочувствие, потом тренировка', (tester) async {
    tester.view.physicalSize = const Size(340, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(setUpModels);
    await tester.pumpWidget(app(const TodayScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Привет, Тест! Я Макс'), findsOneWidget);
    double top(String t) => tester.getTopLeft(find.text(t)).dy;
    expect(top('Как самочувствие?'), lessThan(top('Тренировка дня')));
    expect(find.textContaining('осстановилось'), findsNothing);

    await tester.runAsync(() async {
      await profile.saveCheckIn(CheckIn(day: monday));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('Жми «Начать тренировку»'), findsOneWidget);
    expect(top('Самочувствие учтено'), greaterThan(top('Тренировка дня')));

    // старая запись вручную не считается тренировкой по плану
    WorkoutSession done(String source) => WorkoutSession(
        id: 0, day: DateTime(2026, 12, 19), durationMin: 40, source: source,
        exercises: const ['Планка']);
    await tester.runAsync(() => diary.add(done('manual')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Жми «Начать тренировку»'), findsOneWidget);
    await tester.runAsync(() => diary.add(done('daily')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Жми «Начать тренировку»'), findsNothing);
  });

  testWidgets('фото обрезается до квадрата 256', (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.red, BlendMode.src);
      final wide = await recorder.endRecording().toImage(600, 300);
      final bytes = await wide.toByteData(format: ui.ImageByteFormat.png);
      final out = await squarePng(bytes!.buffer.asUint8List());
      final image = await decodeImageFromList(out);
      expect((image.width, image.height), (256, 256));
    });
  });

  testWidgets('прогноз замирает до опроса, а поздняя тренировка его не меняет', (tester) async {
    tester.view.physicalSize = const Size(340, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await setUpModels();
      WorkoutSession legs(int day) => WorkoutSession(
            id: 0, day: DateTime(2026, 12, day), durationMin: 40, entries: [
              ExerciseEntry(exerciseId: named('Приседания со штангой').id, name: 'Приседания',
                  muscleGroup: 'Ноги', sets: List.filled(8, const SetEntry(weight: 60, reps: 8))),
            ]);
      await diary.add(legs(20));
      await today.freezeForecast();
      await profile.saveCheckIn(CheckIn(day: monday, sore: const {'Ноги'}));
      final before = today.accuracy(tellingOnly: false);
      expect(before.checks.where((c) => c.muscle == 'Ноги').single.hit, isTrue);
      final value = profile.forecasts.single.muscles['Ноги']!.own;
      await diary.add(legs(19));
      await today.freezeForecast();
      expect(profile.forecasts.single.muscles['Ноги']!.own, value);
    });
    await tester.pumpWidget(app(const LearningScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Ждал боль зря'), findsOneWidget);
    expect(find.text('Выгрузить таблицу'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('замена меняет упражнение на другое из той же группы', (tester) async {
    await tester.runAsync(setUpModels);
    final before = today.plan!.items.first;
    expect(today.swap(before), isTrue);
    final after = today.plan!.items.first;
    expect(after.exercise.id, isNot(before.exercise.id));
    expect(after.exercise.muscleGroup, before.exercise.muscleGroup);
  });

  testWidgets('подход отмечается, запускается отдых, в дневник идёт только сделанное',
      (tester) async {
    await tester.runAsync(setUpModels);
    workout.start(today.plan!);
    await tester.pumpWidget(app(const WorkoutScreen()));
    await tester.tap(find.text('Подход готов'));
    await tester.pump();
    expect(workout.doneSets, 1);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('ОТДЫХ'), findsOneWidget);
    expect(find.textContaining('Дальше подход 2 из'), findsOneWidget);
    final total = workout.restTotal;
    await tester.tap(find.text('+15 с'));
    await tester.pump();
    expect(workout.restTotal, total + 15);
    await tester.tap(find.text('Начать подход'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(workout.restUntil, isNull);
    expect(find.text('Подход готов'), findsOneWidget);
    final session = workout.toSession(rpe: 7, notes: '');
    expect(session.setCount, 1);
    await tester.pumpWidget(const SizedBox()); // остановить таймер экрана
  });

  testWidgets('после последнего подхода упражнения открывается следующее', (tester) async {
    await tester.runAsync(setUpModels);
    workout.start(today.plan!);
    await tester.pumpWidget(app(const WorkoutScreen()));
    final first = workout.items.first;
    for (var i = 0; i < first.sets.length; i++) {
      await tester.tap(find.text('Подход готов'));
      await tester.pump(const Duration(milliseconds: 400));
      if (i == first.sets.length - 1) {
        expect(find.text(workout.items[1].exercise.name), findsOneWidget);
      }
      await tester.tap(find.text('Начать подход'));
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.text(workout.items[1].exercise.name), findsOneWidget);
    expect(find.textContaining('2 из ${workout.items.length} упр'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('готовность мышц и план недели на узком телефоне', (tester) async {
    tester.view.physicalSize = const Size(340, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await setUpModels();
      await diary.add(WorkoutSession(id: 0, day: monday, durationMin: 50, rpe: 8, entries: [
        ExerciseEntry(exerciseId: 1, name: 'Приседания со штангой', muscleGroup: 'Ноги',
            sets: List.filled(6, const SetEntry(weight: 80, reps: 5))),
      ]));
    });
    await tester.pumpWidget(app(const ReadinessScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('готовы через'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(app(const WeekScreen()));
    await tester.pumpAndSettle();
    expect(find.text('ГОТОВО'), findsOneWidget);
    expect(find.text('Добавить матч'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('начатую тренировку предлагает продолжить, но не вместо отдыха', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(setUpModels);
    // запись на телефон должна завершиться внутри этого теста
    Future<void> start(DailyPlan p) async {
      workout.start(p);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    await tester.runAsync(() => start(today.plan!));
    await tester.pumpWidget(app(const TodayScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Продолжить, 0 из'), findsOneWidget);
    expect(find.text('Тренировка идёт'), findsNothing);
    // план сменился на отдых: старая тренировка уходит в отдельную карточку
    final rest = today.week.firstWhere((p) => p.type != PlanType.strength);
    await tester.runAsync(() => start(rest));
    await tester.pumpAndSettle();
    expect(find.text('Начать тренировку'), findsOneWidget);
    expect(find.text('Тренировка идёт'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('прогресс считается из дневника', (tester) async {
    tester.view.physicalSize = const Size(340, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await setUpModels();
      for (final (day, kg) in [(DateTime(2026, 11, 30), 70.0), (monday, 80.0)]) {
        await diary.add(WorkoutSession(id: 0, day: day, durationMin: 50, entries: [
          ExerciseEntry(exerciseId: 1, name: 'Приседания со штангой', muscleGroup: 'Ноги',
              sets: [SetEntry(weight: kg - 10, reps: 8), SetEntry(weight: kg, reps: 5)]),
        ]));
      }
    });
    await tester.pumpWidget(app(const StatsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('80 кг × 5'), findsOneWidget);
    expect(find.text('+10 кг'), findsOneWidget);
    expect(find.text('Рабочий вес за 3 недели'), findsOneWidget);
    expect(diary.thisWeekCount(now: monday), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('напоминания берут текст из плана и не ставятся в прошлое', (tester) async {
    await tester.runAsync(setUpModels);
    final list = Reminders.compose(today.week, 9 * 60, monday); // сейчас 10:00
    expect(list, hasLength(6));
    expect(list.first.at, DateTime(2026, 12, 22, 9));
  });

  testWidgets('форма своего упражнения и сброс пароля на узком телефоне', (tester) async {
    tester.view.physicalSize = const Size(340, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(setUpModels);
    await tester.pumpWidget(app(const NewExerciseScreen()));
    await tester.tap(find.text('Сохранить'));
    await tester.pump();
    expect(find.text('Как называется упражнение?'), findsOneWidget); // без имени не уйдёт
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(app(const ResetPasswordScreen(email: 'не почта')));
    await tester.tap(find.text('Получить код'));
    await tester.pump();
    expect(find.text('Код из письма'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
