import 'package:flutter/foundation.dart' show setEquals;
import '../models/exercise.dart';
import '../models/training_profile.dart';
import '../utils/ru_date.dart';
import 'daily_planner.dart';
import 'recovery_learner.dart';

// Реплики Макса. Ничего не выдумывает: пересказывает план и расчёт восстановления.
class Coach {
  static const _plural = {'Ноги', 'Плечи', 'Руки'};
  static const _dative = {
    'Ноги': 'Ногам', 'Грудь': 'Груди', 'Спина': 'Спине',
    'Плечи': 'Плечам', 'Руки': 'Рукам', 'Кор': 'Кору',
  };

  // «ноги, грудь и спина»
  static String list(List<String> muscles) {
    final m = [for (final x in muscles) x.toLowerCase()];
    return m.length < 2 ? m.join() : '${m.sublist(0, m.length - 1).join(', ')} и ${m.last}';
  }

  static String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  // «готова завтра», «готовы через 2 дня»
  static String readyIn(String muscle, int days) {
    final word = _plural.contains(muscle) ? 'готовы' : (muscle == 'Кор' ? 'готов' : 'готова');
    return switch (days) { 0 => word, 1 => '$word завтра', _ => '$word через ${_days(days)}' };
  }

  static String _days(int n) => switch (n) { 1 => 'день', < 5 => '$n дня', _ => '$n дней' };

  // не восстановились, сначала самые уставшие
  static List<String> tired(Map<String, double> readiness) => [
        for (final m in trackedMuscles)
          if ((readiness[m] ?? 1) < DailyPlanner.readyAt) m,
      ]..sort((a, b) => readiness[a]!.compareTo(readiness[b]!));

  // «ноги, грудь и спину»
  static String _on(List<String> muscles) =>
      list([for (final m in muscles) m == 'Спина' ? 'Спину' : m]);

  // Первый вход: дневник пуст, говорить о восстановлении ещё рано.
  // Каждый раз называет один следующий шаг.
  static String welcome(String name, TrainingProfile p, DailyPlan plan, {bool answered = false}) {
    if (answered && plan.type == PlanType.strength) {
      return 'Самочувствие учёл. Жми «Начать тренировку», покажу упражнение и вес. '
          'После каждого подхода нажимай «Подход готов».';
    }
    if (answered) return today(plan, const {});
    final hello = 'Привет, ${name.trim().split(RegExp(r'\s+')).first}! Я Макс, твой тренер. '
        'Настройки получил: ${p.goal.label.toLowerCase()}, ${p.equipment.label.toLowerCase()}, '
        '${plural(p.daysPerWeek, 'раз', 'раза', 'раз')} в неделю.';
    if (plan.type == PlanType.strength && plan.focus.isNotEmpty) {
      return '$hello Первую тренировку собрал на ${_on(plan.focus)}. '
          'Отметь самочувствие, и я её подстрою.';
    }
    final why = plan.reasons.firstOrNull;
    return why == null ? hello : '$hello ${why.text}.';
  }

  static String today(DailyPlan plan, Map<String, double> readiness) {
    final why = plan.reasons.firstOrNull;
    // матч, самочувствие и график важнее пересказа мышц
    if (why != null &&
        (plan.type != PlanType.strength ||
            const {ReasonKind.sport, ReasonKind.wellbeing, ReasonKind.schedule}
                .contains(why.kind))) {
      return '${why.text}.';
    }
    if (plan.focus.isEmpty) return 'Сегодня лёгкая тренировка.';
    final rest = tired(readiness).where((m) => !plan.focus.contains(m)).toList();
    if (rest.isEmpty) return 'Сегодня тренируем ${_on(plan.focus)}. Все мышцы успели отдохнуть.';
    final verb = rest.length > 1 || _plural.contains(rest.first) ? 'отдыхают' : 'отдыхает';
    return 'Сегодня тренируем ${_on(plan.focus)}. ${_capital(list(rest))} ещё $verb.';
  }

  // «Ноги восстанавливаются на 25% дольше обычного»
  static String pace(String muscle, int percent) {
    if (percent.abs() < 5) return 'как у большинства';
    return percent > 0 ? 'на $percent% дольше обычного' : 'на ${-percent}% быстрее обычного';
  }

  // после утреннего опроса: совпал ли прогноз с ответом
  static String? feedback(List<ForecastCheck> today) {
    if (today.isEmpty) return null;
    final missed = [for (final c in today) if (!c.hit) c.muscle];
    if (missed.isEmpty) return 'Макс: прогноз совпал, всё как я ждал';
    return 'Макс: тут я ошибся: ${list(missed)}. Запомнил и учту';
  }

  static String learning(LearningResult r) {
    if (r.checks.isEmpty) {
      return 'Отмечай каждое утро, что болит. Я сравню с прогнозом и пойму, как восстанавливаешься именно ты.';
    }
    final personal = r.pace.keys.where((m) => r.percent(m).abs() >= 5).toList()
      ..sort((a, b) => r.percent(b).abs().compareTo(r.percent(a).abs()));
    if (personal.isEmpty) {
      return r.pace.isEmpty
          ? 'Пока присматриваюсь. Мне нужно хотя бы ${RecoveryLearner.minAnswers} ответа по каждой мышце.'
          : 'Пока ты восстанавливаешься как большинство. Продолжай отмечать, что болит.';
    }
    final m = personal.first;
    final verb = _plural.contains(m) ? 'восстанавливаются' : 'восстанавливается';
    return '$m у тебя $verb ${pace(m, r.percent(m))}. План это уже учитывает.';
  }

  // чем план по личной скорости отличается от плана по общей формуле
  static String difference(DailyPlan own, DailyPlan standard) {
    if (own.type != standard.type) {
      return 'По общей формуле сегодня: ${standard.title.toLowerCase()}. '
          'По твоей: ${own.title.toLowerCase()}.';
    }
    if (!setEquals(own.focus.toSet(), standard.focus.toSet())) {
      return 'По общей формуле сегодня: ${list(standard.focus)}. По твоей: ${list(own.focus)}.';
    }
    String scheme(DailyPlan p) => [for (final i in p.items) '${i.exercise.id}x${i.sets}'].join();
    if (scheme(own) != scheme(standard)) {
      return 'Мышцы те же, но упражнения или число подходов подобраны под тебя.';
    }
    return 'Сегодня план такой же, как по общей формуле.';
  }

  static String recovery(
      Map<String, double> readiness, Set<String> sore, int Function(String) daysUntilReady) {
    final waiting = tired(readiness);
    final ready = [
      for (final m in trackedMuscles)
        if (!waiting.contains(m) && !sore.contains(m)) m,
    ];
    final pain = sore.isEmpty ? '' : ' Болит: ${list(sore.toList())}, пока не нагружаем.';
    if (waiting.isEmpty) {
      return sore.isEmpty ? 'Мышцы свежие, можно нагружать любую мышцу.' : pain.trim();
    }
    final worst = waiting.first;
    final wait = '${_dative[worst]} нужен отдых: ${readyIn(worst, daysUntilReady(worst))}.';
    if (ready.isEmpty) return '$wait$pain';
    final word = ready.length > 1 ? 'готовы' : readyIn(ready.first, 0);
    return '${_capital(list(ready))} $word. $wait$pain';
  }
}
