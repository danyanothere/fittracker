import 'package:flutter/foundation.dart';
import '../data/local_store.dart';
import '../domain/daily_planner.dart';
import '../domain/recovery_learner.dart';
import '../domain/recovery_model.dart';
import '../utils/ru_date.dart';
import 'catalog_model.dart';
import 'diary_model.dart';
import 'exercise.dart';
import 'forecast.dart';
import 'profile_model.dart';
import 'workout_session.dart';

// Связывает данные с движком: любое изменение дневника, анкеты, самочувствия
// или календаря сразу пересчитывает план дня.
class TodayModel extends ChangeNotifier {
  TodayModel({
    required this.catalog,
    required this.diary,
    required this.profile,
    required this.store,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    catalog.addListener(_rebuild);
    diary.addListener(_rebuild);
    profile.addListener(_rebuild);
  }

  final CatalogModel catalog;
  final DiaryModel diary;
  final ProfileModel profile;
  final LocalStore store;
  final DateTime Function() _clock;

  // выбор пользователя на сегодня; живёт до конца дня
  int _variant = 0;
  bool _force = false;
  Map<int, int> _swaps = {}; // id из плана -> id замены
  DateTime? _choicesDay;

  DailyPlan? _plan;
  List<DailyPlan> _week = const [];
  Map<String, double> _readiness = const {};
  LearningResult _learning = const LearningResult();

  DateTime get today => dayOf(_clock());
  DailyPlan? get plan => _plan;
  List<DailyPlan> get week => _week;
  Map<String, double> get readiness => _readiness; // с учётом сегодняшней нагрузки
  bool get isForced => _force;
  LearningResult get learning => _learning; // что приложение узнало о восстановлении

  // Точность считается только по журналу: там прогнозы, записанные до ответа.
  // tellingOnly: без дней, когда ответ был ясен заранее.
  ForecastStats accuracy({bool tellingOnly = true}) => ForecastStats([
        for (final f in profile.forecasts.reversed)
          for (final c in f.checks)
            if (c.telling || !tellingOnly) c,
      ]);

  // через сколько дней мышца будет готова; 0: уже готова
  int daysUntilReady(String muscle) {
    final planner = _planner;
    if (planner == null) return 0;
    for (var n = 0; n < 10; n++) {
      final r = planner.recovery.readinessAt(addDays(today, n), includeToday: true);
      if (r[muscle]! >= DailyPlanner.readyAt) return n;
    }
    return 10;
  }

  WorkoutSession? get doneToday {
    for (final s in diary.sessions) {
      if (daysBetween(s.day, today) == 0) return s;
    }
    return null;
  }

  // Записать прогноз на сегодня. Вызывается перед опросом, пока ответа нет.
  Future<void> freezeForecast() async {
    final base = _baseRecovery;
    final last = profile.checkIn;
    if (base == null || (last != null && daysBetween(last.day, today) == 0)) return;
    final muscles = {
      for (final m in trackedMuscles)
        if (RecoveryLearner.loaded(base, m, today))
          m: MuscleForecast(
            own: base.readinessOf(m, today, pace: _learning.pace[m] ?? 1),
            standard: base.readinessOf(m, today, pace: 1),
            pace: _learning.pace[m] ?? 1,
            telling: RecoveryLearner.telling(base, m, today),
          ),
    };
    if (muscles.isEmpty) return;
    await profile.saveForecast(DayForecast(day: today, madeAt: _clock(), muscles: muscles));
  }

  // План на сегодня по двум формулам, без ручных замен: видно, что изменило обучение.
  ({DailyPlan own, DailyPlan standard})? comparePlans() {
    final own = _planner, standard = _plannerWith(const {});
    if (own == null || standard == null) return null;
    return (
      own: own.plan(today, variant: _variant, force: _force),
      standard: standard.plan(today, variant: _variant, force: _force),
    );
  }

  DailyPlanner? get _planner => _plannerWith(_learning.pace);

  DailyPlanner? _plannerWith(Map<String, double> pace) {
    final p = profile.profile;
    if (p == null || catalog.library.isEmpty || !diary.isLoaded) return null;
    return DailyPlanner(
      exercises: catalog.library,
      profile: p,
      sessions: diary.sessions,
      events: profile.events,
      checkIn: profile.checkIn,
      pace: pace,
    );
  }

  // без личных множителей
  RecoveryModel? get _baseRecovery {
    final p = profile.profile;
    if (p == null || catalog.library.isEmpty || !diary.isLoaded) return null;
    return RecoveryModel(
      exercises: catalog.library,
      sessions: diary.sessions,
      events: profile.events,
      sport: p.sport,
    );
  }

  LearningResult _learn() {
    final base = _baseRecovery;
    if (base == null) return const LearningResult();
    return RecoveryLearner.learn(base, profile.checkIns, today);
  }

  // прочитать сохранённый выбор (вызывается после входа и при возврате в приложение)
  Future<void> restore() async {
    final saved = await store.read('today_choices');
    if (saved is Map<String, dynamic> && saved['day'] == isoDay(today)) {
      _variant = saved['variant'] as int;
      _force = saved['force'] as bool;
      _swaps = (saved['swaps'] as Map<String, dynamic>)
          .map((k, v) => MapEntry(int.parse(k), v as int));
    } else {
      _variant = 0;
      _force = false;
      _swaps = {};
    }
    _choicesDay = today;
    _rebuild();
  }

  Future<void> _saveChoices() => store.write('today_choices', {
        'day': isoDay(today),
        'variant': _variant,
        'force': _force,
        'swaps': _swaps.map((k, v) => MapEntry('$k', v)),
      });

  void _rebuild() {
    // наступил новый день: вчерашний выбор больше не действует
    if (_choicesDay != null && daysBetween(_choicesDay!, today) != 0) {
      _variant = 0;
      _force = false;
      _swaps = {};
      _choicesDay = today;
    }
    _learning = _learn();
    final planner = _planner;
    if (planner == null) {
      _plan = null;
      _week = const [];
      _readiness = const {};
    } else {
      final base = planner.plan(today, variant: _variant, force: _force);
      _plan = _applySwaps(planner, base);
      _week = planner.forecast(today, first: _plan);
      _readiness = planner.recovery.readinessAt(today, includeToday: true);
    }
    notifyListeners();
  }

  DailyPlan _applySwaps(DailyPlanner planner, DailyPlan plan) {
    if (_swaps.isEmpty) return plan;
    return plan.withItems([
      for (final item in plan.items)
        if (_swaps[item.exercise.id] case final id? when catalog.byId(id) != null)
          _sameScheme(planner, plan, item, catalog.byId(id)!)
        else
          item,
    ]);
  }

  PlanItem _sameScheme(DailyPlanner planner, DailyPlan plan, PlanItem old, Exercise e) {
    if (e.isMobility) {
      return PlanItem(
        exercise: e,
        sets: old.sets,
        repsMin: old.repsMin,
        repsMax: old.repsMax,
        restSec: old.restSec,
        target: old.target,
      );
    }
    final normal = planner.buildItem(old.exercise, plan.day);
    return planner.buildItem(e, plan.day, lighten: old.sets < normal.sets);
  }

  void anotherVariant() {
    _variant++;
    _swaps = {};
    _saveChoices();
    _rebuild();
  }

  void trainAnyway(bool value) {
    _force = value;
    _swaps = {};
    _saveChoices();
    _rebuild();
  }

  // false: подходящей замены нет
  bool swap(PlanItem item) {
    final planner = _planner;
    final plan = _plan;
    if (planner == null || plan == null) return false;
    // исходное упражнение в этом месте плана
    var origin = item.exercise.id;
    for (final s in _swaps.entries) {
      if (s.value == item.exercise.id) origin = s.key;
    }
    final next = planner.alternative(plan, item.exercise, {origin, ..._swaps.values});
    if (next == null) {
      if (!_swaps.containsKey(origin)) return false;
      _swaps.remove(origin); // варианты кончились: возвращаемся к исходному
    } else {
      _swaps[origin] = next.id;
    }
    _saveChoices();
    _rebuild();
    return true;
  }

  // подходы за 7 дней и норма: для экрана статистики
  Map<String, (double, double)> weeklyVolume() {
    final planner = _planner;
    if (planner == null) return const {};
    final sets = planner.recovery.weeklySets(today, includeToday: true);
    return {
      for (final m in trackedMuscles)
        m: (sets[m]!, RecoveryModel.weeklyTarget(m, planner.profile)),
    };
  }

  @override
  void dispose() {
    catalog.removeListener(_rebuild);
    diary.removeListener(_rebuild);
    profile.removeListener(_rebuild);
    super.dispose();
  }
}
