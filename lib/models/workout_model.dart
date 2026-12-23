import 'package:flutter/foundation.dart';
import '../data/local_store.dart';
import '../domain/daily_planner.dart';
import 'exercise.dart';
import 'workout_session.dart';
import '../utils/ru_date.dart';

// Подход во время тренировки: значения можно менять, пока не отмечен.
class LiveSet {
  double weight;
  int reps;
  int seconds;
  bool done;
  LiveSet({this.weight = 0, this.reps = 0, this.seconds = 0, this.done = false});

  factory LiveSet.fromJson(Map<String, dynamic> j) => LiveSet(
        weight: (j['weight'] as num).toDouble(),
        reps: j['reps'] as int,
        seconds: j['seconds'] as int,
        done: j['done'] as bool,
      );

  Map<String, dynamic> toJson() =>
      {'weight': weight, 'reps': reps, 'seconds': seconds, 'done': done};
}

class LiveExercise {
  final Exercise exercise;
  final int restSec;
  final String note;
  final List<LiveSet> sets;
  LiveExercise({
    required this.exercise,
    required this.restSec,
    required this.note,
    required this.sets,
  });

  factory LiveExercise.fromJson(Map<String, dynamic> j) => LiveExercise(
        exercise: Exercise.fromJson(j['exercise'] as Map<String, dynamic>),
        restSec: j['restSec'] as int,
        note: j['note'] as String,
        sets: (j['sets'] as List)
            .map((s) => LiveSet.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'exercise': exercise.toJson(),
        'restSec': restSec,
        'note': note,
        'sets': sets.map((s) => s.toJson()).toList(),
      };
}

// Идущая тренировка. Каждое изменение пишется на телефон: если приложение
// закроется, подходы не потеряются.
class WorkoutModel extends ChangeNotifier {
  WorkoutModel(this.store);
  final LocalStore store;
  static const _key = 'live_workout';

  String _title = '';
  DateTime? _startedAt;
  List<LiveExercise> _items = [];
  DateTime? _restUntil;
  int _restTotal = 0;

  bool get isActive => _startedAt != null;
  String get title => _title;
  DateTime? get startedAt => _startedAt;
  List<LiveExercise> get items => _items;
  DateTime? get restUntil => _restUntil;
  int get restTotal => _restTotal;
  int get totalSets => _items.fold(0, (n, e) => n + e.sets.length);
  int get doneSets => _items.fold(0, (n, e) => n + e.sets.where((s) => s.done).length);

  Future<void> restore() async {
    final saved = await store.read(_key);
    _reset();
    if (saved is Map<String, dynamic>) {
      _title = saved['title'] as String;
      _startedAt = DateTime.parse(saved['startedAt'] as String);
      _items = (saved['items'] as List)
          .map((e) => LiveExercise.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    notifyListeners();
  }

  void _reset() {
    _title = '';
    _startedAt = null;
    _items = [];
    _restUntil = null;
  }

  void _changed() {
    if (isActive) {
      store.write(_key, {
        'title': _title,
        'startedAt': _startedAt!.toIso8601String(),
        'items': _items.map((e) => e.toJson()).toList(),
      });
    }
    notifyListeners();
  }

  void start(DailyPlan plan) {
    _title = plan.title;
    _startedAt = DateTime.now();
    _restUntil = null;
    _items = [
      for (final item in plan.items)
        LiveExercise(
          exercise: item.exercise,
          restSec: item.restSec,
          note: item.target.note,
          sets: [
            for (var i = 0; i < item.sets; i++)
              LiveSet(
                weight: item.target.weight,
                reps: item.target.reps,
                seconds: item.target.seconds,
              ),
          ],
        ),
    ];
    _changed();
  }

  void edit(LiveSet set, {double? weight, int? reps, int? seconds}) {
    if (weight != null) set.weight = weight.clamp(0, 999);
    if (reps != null) set.reps = reps.clamp(0, 999);
    if (seconds != null) set.seconds = seconds.clamp(0, 3600);
    _changed();
  }

  void toggle(LiveExercise item, LiveSet set) {
    set.done = !set.done;
    if (set.done) {
      // фактический вес переносится на оставшиеся подходы
      for (final next in item.sets.skip(item.sets.indexOf(set) + 1)) {
        if (!next.done) next.weight = set.weight;
      }
      if (doneSets < totalSets) startRest(item.restSec);
    }
    _changed();
  }

  void addSet(LiveExercise item) {
    final last = item.sets.isEmpty ? LiveSet(reps: 10) : item.sets.last;
    item.sets.add(LiveSet(weight: last.weight, reps: last.reps, seconds: last.seconds));
    _changed();
  }

  void removeSet(LiveExercise item) {
    if (item.sets.length > 1) item.sets.removeLast();
    _changed();
  }

  void startRest(int seconds) {
    _restTotal = seconds;
    _restUntil = DateTime.now().add(Duration(seconds: seconds));
    notifyListeners();
  }

  void extendRest(int seconds) {
    if (_restUntil == null) return;
    final until = _restUntil!.add(Duration(seconds: seconds));
    if (!until.isAfter(DateTime.now())) return stopRest();
    _restTotal = (_restTotal + seconds).clamp(1, 3600);
    _restUntil = until;
    notifyListeners();
  }

  void stopRest() {
    _restUntil = null;
    notifyListeners();
  }

  // в дневник идут только отмеченные подходы
  WorkoutSession toSession({required int rpe, required String notes}) {
    final started = _startedAt!;
    final minutes = DateTime.now().difference(started).inMinutes;
    return WorkoutSession(
      id: 0,
      day: dayOf(started),
      durationMin: minutes.clamp(1, 300), // забытую на ночь тренировку не считаем целиком
      notes: notes,
      rpe: rpe,
      source: 'daily',
      entries: [
        for (final e in _items)
          if (e.sets.any((s) => s.done))
            ExerciseEntry(
              exerciseId: e.exercise.id,
              name: e.exercise.name,
              muscleGroup: e.exercise.muscleGroup,
              sets: [
                for (final s in e.sets)
                  if (s.done) SetEntry(weight: s.weight, reps: s.reps, seconds: s.seconds),
              ],
            ),
      ],
    );
  }

  Future<void> finish() async {
    _reset();
    await store.remove(_key);
    notifyListeners();
  }
}
