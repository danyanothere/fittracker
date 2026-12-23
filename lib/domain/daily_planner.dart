import '../models/exercise.dart';
import '../models/training_profile.dart';
import '../models/workout_session.dart';
import '../utils/ru_date.dart';
import 'progression.dart';
import 'recovery_model.dart';

enum PlanType { strength, recovery, match }

enum ReasonKind { recovery, volume, sport, wellbeing, schedule, progress }

// Одна причина решения. Показывается человеку как есть.
class PlanReason {
  final ReasonKind kind;
  final String text;
  const PlanReason(this.kind, this.text);
}

class PlanItem {
  final Exercise exercise;
  final int sets;
  final int repsMin;
  final int repsMax;
  final int restSec;
  final LoadTarget target;

  const PlanItem({
    required this.exercise,
    required this.sets,
    required this.repsMin,
    required this.repsMax,
    required this.restSec,
    required this.target,
  });

  String get summary {
    if (exercise.measure == Measure.time) return '$sets × ${target.seconds} с';
    final reps = '$sets × $repsMin-$repsMax';
    return exercise.measure == Measure.weight
        ? '$reps, ${formatWeight(target.weight)} кг'
        : '$sets × ${target.reps}';
  }

  int get seconds {
    final work = exercise.measure == Measure.time ? target.seconds : 40;
    return sets * (work + restSec) + 45; // 45 с на переход
  }
}

class DailyPlan {
  final DateTime day;
  final PlanType type;
  final String title;
  final List<String> focus; // мышцы дня
  final List<PlanItem> items;
  final List<PlanReason> reasons;

  const DailyPlan({
    required this.day,
    required this.type,
    required this.title,
    required this.focus,
    required this.items,
    required this.reasons,
  });

  int get minutes {
    final work = items.fold(0, (s, i) => s + i.seconds) / 60;
    return (work + (type == PlanType.strength ? DailyPlanner.warmupMin : 0)).round();
  }

  DailyPlan withItems(List<PlanItem> items) => DailyPlan(
      day: day, type: type, title: title, focus: focus, items: items, reasons: reasons);
}

// Подбор тренировки на конкретный день. Чистая функция от данных: одинаковый
// вход всегда даёт одинаковый план, поэтому её легко проверять тестами и она
// работает без интернета.
class DailyPlanner {
  DailyPlanner({
    required this.exercises,
    required this.profile,
    required this.sessions,
    this.events = const [],
    this.checkIn,
    Map<String, double> pace = const {},
  }) : recovery = RecoveryModel(
          exercises: exercises,
          sessions: sessions,
          events: events,
          sport: profile.sport,
          pace: pace,
        );

  final List<Exercise> exercises;
  final TrainingProfile profile;
  final List<WorkoutSession> sessions;
  final List<SportEvent> events;
  final CheckIn? checkIn; // действует только на свой день
  final RecoveryModel recovery;

  static const warmupMin = 5;
  static const defaultMinutes = 45;
  static const readyAt = 0.85; // выше: мышца готова к полной нагрузке
  static const minReadiness = 0.55; // ниже: мышцу не нагружаем
  static const _maxItems = 7;

  CheckIn? _checkInFor(DateTime day) =>
      checkIn != null && daysBetween(checkIn!.day, day) == 0 ? checkIn : null;

  List<SportEvent> eventsOn(DateTime day) =>
      events.where((e) => daysBetween(e.day, day) == 0).toList();

  bool _trainedOn(DateTime day) =>
      sessions.any((s) => !s.isRecovery && daysBetween(s.day, day) == 0);

  // force: пользователь сам решил тренироваться в день отдыха
  DailyPlan plan(DateTime date, {int variant = 0, bool force = false}) {
    final day = dayOf(date);
    final check = _checkInFor(day);
    final today = eventsOn(day);
    final matches = today.where((e) => e.isMatch);
    if (matches.isNotEmpty && !force) return _matchDay(day, matches.first, check);

    final readiness = recovery.readinessAt(day);
    if (!force) {
      final reason = _restReason(day, check, readiness);
      if (reason != null) return _recoveryDay(day, reason, readiness, check);
    }
    return _strength(day, check, readiness, today, variant, force);
  }

  // ----------------------------------------------------------- день отдыха

  PlanReason? _restReason(DateTime day, CheckIn? check, Map<String, double> readiness) {
    if (check != null && check.readiness < 2) {
      return PlanReason(ReasonKind.wellbeing,
          'Сон ${check.sleep}/5, энергия ${check.energy}/5: сегодня полезнее отдохнуть');
    }

    bool loaded(DateTime d) => _trainedOn(d) || eventsOn(d).isNotEmpty;
    if ([1, 2, 3].every((n) => loaded(addDays(day, -n)))) {
      return const PlanReason(ReasonKind.schedule, 'Три дня подряд с нагрузкой, нужен день отдыха');
    }

    final monday = mondayOf(day);
    var done = 0;
    for (var d = monday; daysBetween(d, day) > 0; d = addDays(d, 1)) {
      if (_trainedOn(d)) done++;
    }
    final remaining = profile.daysPerWeek - done;
    if (remaining <= 0) {
      return PlanReason(ReasonKind.schedule,
          'Цель недели выполнена: $done из ${profile.daysPerWeek}. Дальше восстанавливаемся');
    }
    // тренировки распределяются по неделе, а не идут подряд
    final daysLeft = 8 - day.weekday;
    if (_trainedOn(addDays(day, -1)) && daysLeft > remaining) {
      return PlanReason(
          ReasonKind.schedule,
          'Вчера была тренировка, а до конца недели ещё ${plural(daysLeft, 'день', 'дня', 'дней')} '
          'на ${plural(remaining, 'тренировку', 'тренировки', 'тренировок')}');
    }

    final available = _availableMuscles(day, check, readiness);
    if (available.isEmpty) {
      return const PlanReason(
          ReasonKind.recovery, 'Ни одна группа мышц пока не готова к новой нагрузке');
    }
    return null;
  }

  DailyPlan _recoveryDay(
      DateTime day, PlanReason why, Map<String, double> readiness, CheckIn? check) {
    final tired = trackedMuscles.where((m) => readiness[m]! < readyAt).toList()
      ..sort((a, b) => readiness[a]!.compareTo(readiness[b]!));
    final focus = {...?check?.sore, ...tired}.take(2).toList();
    return DailyPlan(
      day: day,
      type: PlanType.recovery,
      title: 'День восстановления',
      focus: focus,
      items: _mobility(day, focus, count: 5, sets: 2),
      reasons: [
        why,
        for (final m in tired.take(2))
          PlanReason(ReasonKind.recovery,
              '$m: ${(readiness[m]! * 100).round()}%, добавлена растяжка этой зоны'),
        ..._sportAhead(day),
      ],
    );
  }

  DailyPlan _matchDay(DateTime day, SportEvent match, CheckIn? check) {
    final focus = profile.sport.keyMuscles.toList();
    return DailyPlan(
      day: day,
      type: PlanType.match,
      title: 'День ${profile.sport.eventOf}',
      focus: focus,
      items: _mobility(day, focus, count: 4, sets: 1),
      reasons: [
        PlanReason(ReasonKind.sport, 'Сегодня «${match.label}»: силовой не будет, бережём силы'),
        const PlanReason(ReasonKind.sport, 'Короткая разминка подготовит суставы к игре'),
        if (check != null && check.readiness < 2.5)
          const PlanReason(
              ReasonKind.wellbeing, 'Самочувствие ниже обычного, удели разминке больше времени'),
      ],
    );
  }

  List<PlanItem> _mobility(DateTime day, List<String> focus, {required int count, required int sets}) {
    final pool = exercises.where((e) => e.isMobility).toList();
    double score(Exercise e) =>
        focus.where(e.secondary.containsKey).length * 2.0 + _jitter(e.id, day, 0);
    pool.sort((a, b) => score(b).compareTo(score(a)));
    return [
      for (final e in pool.take(count))
        PlanItem(
          exercise: e,
          sets: sets,
          repsMin: 0,
          repsMax: 0,
          restSec: 15,
          target: LoadTarget(
            seconds: e.name == 'Спокойная ходьба' ? 300 : 40,
            note: 'Спокойно, без боли',
          ),
        ),
    ];
  }

  List<PlanReason> _sportAhead(DateTime day) {
    final tomorrow = eventsOn(addDays(day, 1)).where((e) => e.isMatch);
    if (tomorrow.isEmpty) return const [];
    return [
      PlanReason(ReasonKind.sport, 'Завтра «${tomorrow.first.label}»: отдых сегодня кстати'),
    ];
  }

  // ------------------------------------------------------------- силовая

  // мышцы, которые можно грузить в этот день
  List<String> _availableMuscles(DateTime day, CheckIn? check, Map<String, double> readiness) {
    final protected = _protected(day);
    return trackedMuscles
        .where((m) =>
            readiness[m]! >= minReadiness &&
            recovery.daysSince(m, day) != 1 && // два дня подряд одну мышцу не грузим
            !(check?.sore.contains(m) ?? false) &&
            !protected.contains(m))
        .toList();
  }

  // до и после матча и в день спортивной тренировки бережём рабочие мышцы спорта
  Set<String> _protected(DateTime day) {
    final near = [-1, 1].any((n) => eventsOn(addDays(day, n)).any((e) => e.isMatch));
    return near || eventsOn(day).isNotEmpty ? profile.sport.keyMuscles : const {};
  }

  DailyPlan _strength(DateTime day, CheckIn? check, Map<String, double> readiness,
      List<SportEvent> today, int variant, bool force) {
    final weekly = recovery.weeklySets(day);
    double deficit(String m) {
      final target = RecoveryModel.weeklyTarget(m, profile);
      return ((target - weekly[m]!) / target).clamp(0.0, 1.0);
    }

    // главный критерий: насколько мышца свежая и сколько ей не хватает за неделю
    double score(String m) => readiness[m]! * (0.4 + 0.6 * deficit(m));

    var muscles = _availableMuscles(day, check, readiness);
    if (muscles.isEmpty) {
      // принудительная тренировка: берём самые свежие, но не больные и не под матч
      muscles = trackedMuscles
          .where((m) => !(check?.sore.contains(m) ?? false) && !_protected(day).contains(m))
          .toList();
    }
    // крупные мышцы при равном счёте важнее мелких
    double rank(String m) =>
        score(m) + (m == 'Ноги' || m == 'Спина' || m == 'Грудь' ? 0.08 : 0.0);
    muscles.sort((a, b) {
      final c = rank(b).compareTo(rank(a));
      return c != 0 ? c : trackedMuscles.indexOf(a).compareTo(trackedMuscles.indexOf(b));
    });

    final minutes = check?.minutes ?? defaultMinutes;
    final groupCount = minutes <= 25 ? 2 : (minutes <= 45 ? 3 : 4);
    final focus = muscles.take(groupCount).toList();

    final matchTomorrow = eventsOn(addDays(day, 1)).where((e) => e.isMatch).toList();
    final matchYesterday = eventsOn(addDays(day, -1)).where((e) => e.isMatch).toList();
    final weak = check != null && check.readiness < 3;
    final lighten = weak || force || matchTomorrow.isNotEmpty;
    final avoid = {
      ...?check?.sore,
      ..._protected(day),
      for (final m in trackedMuscles)
        if (readiness[m]! < minReadiness) m,
    };

    final items = _pickItems(day, focus, avoid, minutes, variant, lighten);

    final fresh = focus.where((m) => recovery.daysSince(m, day) == null).toList();
    final reasons = <PlanReason>[
      if (force)
        const PlanReason(ReasonKind.schedule, 'По графику сегодня отдых, поэтому нагрузка снижена'),
      if (matchTomorrow.isNotEmpty)
        PlanReason(
            ReasonKind.sport,
            'Завтра «${matchTomorrow.first.label}»: '
            '${profile.sport.keyMuscles.isEmpty ? '' : 'не трогаем ${_list(profile.sport.keyMuscles)} и '}'
            'убираем один подход'),
      if (matchYesterday.isNotEmpty && matchTomorrow.isEmpty && profile.sport.keyMuscles.isNotEmpty)
        PlanReason(
            ReasonKind.sport,
            'Вчера был «${matchYesterday.first.label}»: '
            '${_list(profile.sport.keyMuscles)} ещё восстанавливаются'),
      if (today.isNotEmpty && profile.sport.keyMuscles.isNotEmpty)
        PlanReason(
            ReasonKind.sport,
            'Сегодня ещё «${today.first.label}»: ${_list(profile.sport.keyMuscles)} '
            'получат нагрузку там'),
      if (weak)
        PlanReason(ReasonKind.wellbeing,
            'Сон ${check.sleep}/5, энергия ${check.energy}/5: минус подход и минус 10% веса'),
      if (check != null && check.sore.isNotEmpty)
        PlanReason(ReasonKind.wellbeing, 'Болит: ${_list(check.sore)}. Эти мышцы отдыхают'),
      for (final m in trackedMuscles)
        if (readiness[m]! < minReadiness &&
            recovery.readinessOf(m, day, pace: 1) >= minReadiness)
          PlanReason(ReasonKind.recovery,
              '$m: по твоим ответам нужно больше отдыха, чем обычно, сегодня без нагрузки'),
      if (fresh.isNotEmpty)
        PlanReason(ReasonKind.volume, '${_list(fresh, capitalize: true)}: в дневнике ещё нет нагрузки, пора начать'),
      for (final m in focus)
        if (!fresh.contains(m)) _whyMuscle(m, day, readiness[m]!, weekly[m]!),
      if (check != null && check.minutes != defaultMinutes)
        PlanReason(ReasonKind.schedule, 'План уложен в ${check.minutes} минут'),
    ];

    return DailyPlan(
      day: day,
      type: PlanType.strength,
      title: focus.isEmpty ? 'Лёгкая тренировка' : focus.join(' + '),
      focus: focus,
      items: items,
      reasons: reasons,
    );
  }

  PlanReason _whyMuscle(String m, DateTime day, double ready, double sets) {
    final since = recovery.daysSince(m, day)!;
    final target = RecoveryModel.weeklyTarget(m, profile).round();
    final percent = (ready * 100).round();
    final ago = since == 1 ? 'вчера' : '${plural(since, 'день', 'дня', 'дней')} назад';
    return PlanReason(ReasonKind.recovery,
        '$m: готовность $percent%, нагрузка была $ago, за неделю ${sets.round()} из $target подходов');
  }

  static String _list(Iterable<String> items, {bool capitalize = false}) {
    final text = items.map((m) => m.toLowerCase()).join(', ');
    return capitalize && text.isNotEmpty ? text[0].toUpperCase() + text.substring(1) : text;
  }

  ({int repsMin, int repsMax, int sets, int rest}) _scheme(Exercise e) {
    final beginner = profile.level == 1;
    final s = switch (profile.goal) {
      Goal.strength => e.compound && e.measure == Measure.weight
          ? (repsMin: beginner ? 6 : 4, repsMax: beginner ? 8 : 6, sets: 4, rest: 150)
          : (repsMin: 8, repsMax: 10, sets: 3, rest: 90),
      Goal.muscle => (repsMin: 8, repsMax: 12, sets: e.compound ? 4 : 3, rest: 90),
      Goal.fatloss => (repsMin: 12, repsMax: 15, sets: 3, rest: 60),
      Goal.endurance => (repsMin: 15, repsMax: 20, sets: 3, rest: 45),
      Goal.health => (repsMin: 10, repsMax: 12, sets: 3, rest: 75),
    };
    return (
      repsMin: s.repsMin,
      repsMax: s.repsMax,
      sets: beginner && s.sets > 3 ? 3 : s.sets,
      rest: s.rest,
    );
  }

  PlanItem buildItem(Exercise e, DateTime day, {bool lighten = false}) {
    final s = _scheme(e);
    return PlanItem(
      exercise: e,
      sets: lighten ? (s.sets - 1).clamp(2, 5) : s.sets,
      repsMin: s.repsMin,
      repsMax: s.repsMax,
      restSec: s.rest,
      target: Progression.suggest(
        exercise: e,
        sessions: sessions,
        day: day,
        profile: profile,
        repsMin: s.repsMin,
        repsMax: s.repsMax,
        lighten: lighten,
      ),
    );
  }

  bool _fits(Exercise e, Set<String> avoid) =>
      !e.isMobility &&
      e.level <= profile.level &&
      profile.equipment.allows(e.equipment) &&
      !RecoveryModel.loadOf(e).entries.any((l) => l.value >= 0.4 && avoid.contains(l.key));

  // проверенная классика идёт раньше редких вариантов
  static const _basics = {
    'Приседания со штангой', 'Жим ногами в тренажёре', 'Выпады с гантелями',
    'Румынская тяга с гантелями', 'Кубковые приседания', 'Приседания с весом тела', 'Выпады назад',
    'Жим штанги лёжа', 'Жим гантелей лёжа', 'Отжимания от пола', 'Отжимания с колен',
    'Становая тяга', 'Подтягивания', 'Тяга верхнего блока', 'Тяга штанги в наклоне',
    'Тяга гантели в наклоне', 'Горизонтальная тяга блока', 'Жим гантелей стоя', 'Жим штанги стоя',
    'Махи гантелями в стороны', 'Подъём штанги на бицепс', 'Разгибания на трицепс',
    'Молотки с гантелями', 'Планка', 'Скручивания на пресс',
  };

  double _exerciseScore(Exercise e, DateTime day, int variant, {required bool wantCompound}) {
    var score = 0.0;
    if (e.compound == wantCompound) score += 3;
    if (_basics.contains(e.name)) score += 1.5;
    score += e.level * 0.5; // из доступных уровню предпочитаем более сложные
    if (e.measure == Measure.weight) score += 1; // с весом проще прогрессировать
    if (profile.goal == Goal.strength && e.equipment == 'barbell') score += 1;
    final previous = Progression.last(e, sessions, day);
    if (previous != null) {
      final ago = daysBetween(previous.$1.day, day);
      score += ago <= 4 ? -2 : 1; // не повторять подряд, но и не бросать прогресс
    }
    return score + _jitter(e.id, day, variant) * (variant == 0 ? 0.8 : 3);
  }

  List<PlanItem> _pickItems(DateTime day, List<String> focus, Set<String> avoid, int minutes,
      int variant, bool lighten) {
    final picked = <PlanItem>[];
    final used = <int>{};
    var left = (minutes - warmupMin) * 60;

    bool tryAdd(String group, {required bool compound}) {
      if (picked.length >= _maxItems) return false;
      final pool = exercises
          .where((e) => e.muscleGroup == group && !used.contains(e.id) && _fits(e, avoid))
          .toList();
      if (pool.isEmpty) return false;
      final scores = {
        for (final e in pool) e.id: _exerciseScore(e, day, variant, wantCompound: compound),
      };
      pool.sort((a, b) => scores[b.id]!.compareTo(scores[a.id]!));
      final item = buildItem(pool.first, day, lighten: lighten);
      if (picked.isNotEmpty && item.seconds > left) return false;
      picked.add(item);
      used.add(item.exercise.id);
      left -= item.seconds;
      return true;
    }

    for (final m in focus) {
      tryAdd(m, compound: true);
    }
    if (profile.goal == Goal.fatloss || profile.goal == Goal.endurance) {
      tryAdd(fullBodyGroup, compound: false);
    }
    // второй и третий круг: добираем упражнения, пока хватает времени
    for (var round = 0; round < 2; round++) {
      for (final m in focus) {
        tryAdd(m, compound: false);
      }
    }
    return picked;
  }

  // замена одного упражнения на другое из той же группы
  Exercise? alternative(DailyPlan plan, Exercise current, Set<int> excluded) {
    final inPlan = {for (final i in plan.items) i.exercise.id};
    final check = _checkInFor(plan.day);
    final readiness = recovery.readinessAt(plan.day);
    final avoid = {
      ...?check?.sore,
      ..._protected(plan.day),
      for (final m in trackedMuscles)
        if (readiness[m]! < minReadiness) m,
    }..remove(current.muscleGroup);
    final pool = exercises
        .where((e) =>
            e.muscleGroup == current.muscleGroup &&
            !inPlan.contains(e.id) &&
            !excluded.contains(e.id) &&
            (current.isMobility || _fits(e, avoid)))
        .toList();
    if (pool.isEmpty) return null;
    pool.sort((a, b) => _exerciseScore(b, plan.day, 0, wantCompound: current.compound)
        .compareTo(_exerciseScore(a, plan.day, 0, wantCompound: current.compound)));
    return pool.first;
  }

  // ------------------------------------------------------------ прогноз

  // План на несколько дней: каждый следующий день считается так,
  // будто предыдущие выполнены.
  List<DailyPlan> forecast(DateTime from, {int days = 7, DailyPlan? first}) {
    final result = <DailyPlan>[];
    final simulated = List.of(sessions);
    for (var i = 0; i < days; i++) {
      final day = addDays(dayOf(from), i);
      final planner = DailyPlanner(
        exercises: exercises,
        profile: profile,
        sessions: simulated,
        events: events,
        checkIn: checkIn,
      );
      final plan = i == 0 && first != null ? first : planner.plan(day);
      result.add(plan);
      final alreadyDone = i == 0 && _trainedOn(day);
      if (plan.type == PlanType.strength && !alreadyDone) {
        simulated.add(WorkoutSession(
          id: 0,
          day: day,
          durationMin: plan.minutes,
          rpe: 7,
          entries: [
            for (final item in plan.items)
              ExerciseEntry(
                exerciseId: item.exercise.id,
                name: item.exercise.name,
                muscleGroup: item.exercise.muscleGroup,
                sets: List.filled(
                  item.sets,
                  SetEntry(
                    weight: item.target.weight,
                    reps: item.target.reps,
                    seconds: item.target.seconds,
                  ),
                ),
              ),
          ],
        ));
      }
    }
    return result;
  }

  // псевдослучайность 0..1: разнообразие по дням без потери повторяемости
  static double _jitter(int id, DateTime day, int variant) {
    var h = id * 73856093 ^ (day.year * 372 + day.month * 31 + day.day) * 19349663 ^ variant * 83492791;
    h = (h ^ (h >> 13)) & 0x7fffffff;
    h = (h * 1103515 + 12345) & 0x7fffffff;
    return (h % 1000) / 1000;
  }
}
