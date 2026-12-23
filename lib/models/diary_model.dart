import 'package:flutter/foundation.dart';
import '../data/result.dart';
import '../data/session_repository.dart';
import '../utils/ru_date.dart';
import 'workout_session.dart';

// Рекорд в упражнении: лучший расчётный максимум.
typedef PersonalRecord = ({String name, SetEntry set, DateTime day});

// Состояние журнала тренировок: триада + мутации через хранилище + агрегаты.
class DiaryModel extends ChangeNotifier {
  DiaryModel(this._repository);
  final SessionRepository _repository;

  bool _loading = false;
  bool _loaded = false;
  bool _offline = false;
  String? _error;
  List<WorkoutSession> _sessions = const [];

  bool get isLoading => _loading;
  bool get isLoaded => _loaded; // хотя бы раз получили данные
  bool get isOffline => _offline;
  String? get error => _error;
  List<WorkoutSession> get sessions => List.unmodifiable(_sessions);
  int get pendingCount => _sessions.where((s) => s.isPending).length;

  WorkoutSession? byId(int id) {
    for (final s in _sessions) {
      if (s.id == id) return s;
    }
    return null;
  }

  // агрегаты читает экран статистики — одна весть обновляет и его
  int get count => _sessions.length;
  int get totalMinutes => _sessions.fold(0, (sum, s) => sum + s.durationMin);
  int get avgMinutes =>
      _sessions.isEmpty ? 0 : (totalMinutes / _sessions.length).round();
  double get totalVolume => _sessions.fold(0, (sum, s) => sum + s.volume);

  // день (без времени) -> сколько тренировок
  Map<DateTime, int> get trainingDays {
    final map = <DateTime, int>{};
    for (final s in _sessions) {
      map[dayOf(s.day)] = (map[dayOf(s.day)] ?? 0) + 1;
    }
    return map;
  }

  // Дней с силовой тренировкой на текущей неделе. Считаем дни, а не записи:
  // так же считает движок плана, иначе кольцо цели и план спорили бы.
  int thisWeekCount({DateTime? now}) {
    final monday = mondayOf(now ?? DateTime.now());
    return {
      for (final s in _sessions)
        if (!s.isRecovery && daysBetween(monday, s.day) >= 0 && daysBetween(monday, s.day) < 7)
          dayOf(s.day),
    }.length;
  }

  // сколько недель подряд была тренировка. Текущая неделя без тренировки
  // серию не обрывает: она ещё не закончилась.
  int weekStreak({DateTime? now}) {
    final weeks = trainingDays.keys.map(mondayOf).toSet();
    var cursor = mondayOf(now ?? DateTime.now());
    if (!weeks.contains(cursor)) cursor = addDays(cursor, -7);
    var streak = 0;
    while (weeks.contains(cursor)) {
      streak++;
      cursor = addDays(cursor, -7);
    }
    return streak;
  }

  // тренировок по неделям, от старой к текущей
  List<(DateTime, int)> perWeek({int weeks = 8, DateTime? now}) {
    final current = mondayOf(now ?? DateTime.now());
    return [
      for (var i = weeks - 1; i >= 0; i--)
        (
          addDays(current, -7 * i),
          _sessions.where((s) => mondayOf(s.day) == addDays(current, -7 * i)).length,
        ),
    ];
  }

  // лучший результат в каждом упражнении с весом, самые тяжёлые сверху
  List<PersonalRecord> get records {
    final best = <String, PersonalRecord>{};
    for (final s in _sessions) {
      for (final e in s.entries) {
        for (final set in e.sets) {
          if (set.oneRepMax <= 0) continue;
          final old = best[e.name];
          if (old == null || set.oneRepMax > old.set.oneRepMax) {
            best[e.name] = (name: e.name, set: set, day: s.day);
          }
        }
      }
    }
    return best.values.toList()..sort((a, b) => b.set.oneRepMax.compareTo(a.set.oneRepMax));
  }

  // история одного упражнения от старых к новым
  List<(DateTime, ExerciseEntry)> historyOf(String exerciseName) => [
        for (final s in _sessions.reversed)
          for (final e in s.entries)
            if (e.name == exerciseName && e.sets.isNotEmpty) (s.day, e),
      ];

  // Лучший вес за каждую тренировку; только упражнения, где есть что сравнить.
  Map<String, List<(DateTime, double)>> get weightProgress {
    final result = <String, List<(DateTime, double)>>{};
    for (final s in _sessions.reversed) {
      for (final e in s.entries) {
        final top = e.sets.fold(0.0, (m, x) => x.weight > m ? x.weight : m);
        if (top <= 0) continue;
        final points = result.putIfAbsent(e.name, () => []);
        if (points.isNotEmpty && daysBetween(points.last.$1, s.day) == 0) {
          if (top > points.last.$2) points.last = (s.day, top);
        } else {
          points.add((s.day, top));
        }
      }
    }
    return result..removeWhere((_, p) => p.length < 2);
  }

  // какие упражнения этой тренировки побили прежний максимум
  List<String> newRecordsIn(WorkoutSession session) {
    final result = <String>[];
    for (final e in session.entries) {
      if (e.bestOneRepMax <= 0) continue;
      var before = 0.0;
      for (final s in _sessions) {
        if (s.id == session.id) continue;
        for (final old in s.entries) {
          if (old.name == e.name && old.bestOneRepMax > before) before = old.bestOneRepMax;
        }
      }
      if (before > 0 && e.bestOneRepMax > before + 0.01) result.add(e.name);
    }
    return result;
  }

  Future<void> load() async {
    _loading = !_loaded; // обновление не прячет уже показанные данные
    _error = null;
    notifyListeners();
    switch (await _repository.fetchAll()) {
      case Ok(:final value):
        _sessions = value.items;
        _offline = value.fromCache;
        _loaded = true;
      case Err(:final msg):
        _error = msg;
    }
    _loading = false;
    notifyListeners();
  }

  void clear() {
    _sessions = const [];
    _loaded = false;
    _offline = false;
    _error = null;
    notifyListeners();
  }

  // Err при провале, при успехе сохранённая запись
  Future<Result<WorkoutSession>> add(WorkoutSession draft) async {
    final Result<WorkoutSession> result;
    try {
      result = await _repository.create(draft);
    } catch (e, stack) {
      debugPrint('Тренировка не сохранилась: $e\n$stack');
      return const Err('Не получилось сохранить. Тренировка на месте, попробуй ещё раз');
    }
    if (result case Ok(:final value)) {
      _sessions = [value, ..._sessions]..sort((a, b) => b.day.compareTo(a.day));
      _offline = value.isPending;
      notifyListeners(); // список, статистика, план дня — узнают все
    }
    return result;
  }

  Future<String?> remove(int id) async {
    switch (await _repository.delete(id)) {
      case Ok():
        _sessions = _sessions.where((s) => s.id != id).toList();
        notifyListeners();
        return null;
      case Err(:final msg):
        return msg;
    }
  }
}
