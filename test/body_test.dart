import 'dart:io';
import 'seed.dart';
import 'package:fit_track/widgets/exercise_art.dart';
import 'package:fit_track/domain/progression.dart';
import 'package:fit_track/models/exercise.dart';
import 'package:fit_track/models/training_profile.dart';
import 'package:fit_track/screens/edit_profile_screen.dart';
import 'package:fit_track/theme.dart';
import 'package:fit_track/data/api_client.dart';
import 'package:fit_track/data/local_store.dart';
import 'package:fit_track/data/profile_repository.dart';
import 'package:fit_track/data/token_store.dart';
import 'package:fit_track/models/profile_model.dart';
import 'package:fit_track/widgets/body_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'seed.dart' as seed;

void main() {
  test('пол сохраняется, а старая анкета без него читается', () {
    const p = TrainingProfile(sex: Sex.female);
    expect(TrainingProfile.fromJson(p.toJson()).sex, Sex.female);
    expect(TrainingProfile.fromJson(p.toJson()..remove('sex')).sex, Sex.male);
  });

  test('стартовый вес для женщины осторожнее', () {
    double start(Sex sex) => Progression.suggest(
          exercise: seed.named('Жим штанги лёжа'),
          sessions: const [],
          day: DateTime(2026, 12, 21),
          profile: TrainingProfile(sex: sex, weightKg: 80, level: 3),
          repsMin: 8,
          repsMax: 12,
        ).weight;
    expect(start(Sex.female), lessThan(start(Sex.male)));
    expect(start(Sex.female), greaterThanOrEqualTo(20)); // пустой гриф
  });

  test('палец на 3D-манекене попадает в нужную мышцу', () {
    String? front(double x, double y) => BodyFigure.hit(Sex.male, 'front', x, y);
    expect(front(0.42, 0.21), 'Грудь');
    expect(front(0.5, 0.33), 'Кор');
    expect(front(0.24, 0.2), 'Плечи');
    expect(front(0.2, 0.32), 'Руки');
    expect(front(0.37, 0.65), 'Ноги');
    expect(front(0.5, 0.04), isNull); // голова
    expect(BodyFigure.hit(Sex.male, 'back', 0.45, 0.3), 'Спина');
    expect(BodyFigure.hit(Sex.female, 'front', 0.5, 0.25), 'Грудь'); // и по топу тоже
    expect(BodyFigure.hit(Sex.female, 'front', 0.5, 0.36), 'Кор');
    expect(BodyFigure.hit(Sex.female, 'front', 0.32, 0.2), 'Плечи');
    expect(BodyFigure.hit(Sex.female, 'back', 0.5, 0.3), 'Спина');
  });

  for (final sex in Sex.values) {
    testWidgets('тап по фигуре: ${sex.label}', (tester) async {
      final hits = <String>[];
      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: Center(
          child: SizedBox(
            height: 400,
            child: BodyFigure(sex: sex, view: BodyView.front, onSelect: hits.add),
          ),
        ),
      ));
      final box = tester.getRect(find.byType(BodyFigure));
      await tester.tapAt(box.topLeft + Offset(box.width * 0.5, box.height * 0.35));
      await tester.tapAt(box.topLeft + Offset(box.width * 0.38, box.height * 0.65));
      expect(hits, ['Кор', 'Ноги']);
      expect(hits.every(trackedMuscles.contains), isTrue);
    });
  }

  test('картинки упражнений есть на диске и названы как в справочнике', () {
    var count = 0;
    for (final sex in Sex.values) {
      for (final e in library) {
        final asset = ExerciseArt.assetFor(e.name, sex);
        if (asset == null) continue;
        count++;
        expect(File(asset).existsSync(), isTrue, reason: asset);
      }
    }
    expect(count, 16); // по 8 для мужчины и женщины
  });

  testWidgets('анкета не идёт дальше, пока пол не выбран', (tester) async {
    tester.view.physicalSize = const Size(340, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final tokens = TokenStore();
    final model = ProfileModel(
        ProfileRepository(ApiClient('http://x', tokens), LocalStore(tokens)));
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: model,
      child: MaterialApp(
          theme: buildTheme(Brightness.dark), home: const EditProfileScreen(onboarding: true)),
    ));
    FilledButton next() => tester.widget(find.byType(FilledButton));
    expect(next().onPressed, isNull);
    await tester.tap(find.text('Женщина'));
    await tester.pumpAndSettle();
    expect(next().onPressed, isNotNull);
    await tester.tap(find.text('Дальше'));
    await tester.pumpAndSettle();
    expect(find.text('КАКАЯ ЦЕЛЬ?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
