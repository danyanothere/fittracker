import '../models/exercise.dart';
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
    if (rest.isEmpty) return 'Сегодня ${list(plan.focus)}. Остальное тоже восстановилось.';
    final verb = rest.length > 1 || _plural.contains(rest.first) ? 'отдыхают' : 'отдыхает';
    return 'Сегодня ${list(plan.focus)}. ${_capital(list(rest))} ещё $verb.';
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

  static String recovery(
      Map<String, double> readiness, Set<String> sore, int Function(String) daysUntilReady) {
    final waiting = tired(readiness);
    final ready = [
      for (final m in trackedMuscles)
        if (!waiting.contains(m) && !sore.contains(m)) m,
    ];
    final pain = sore.isEmpty ? '' : ' Болит: ${list(sore.toList())}, пока не нагружаем.';
    if (waiting.isEmpty) {
      return sore.isEmpty ? 'Всё восстановилось, можно нагружать любую мышцу.' : pain.trim();
    }
    final worst = waiting.first;
    final wait = '${_dative[worst]} нужен отдых: ${readyIn(worst, daysUntilReady(worst))}.';
    if (ready.isEmpty) return '$wait$pain';
    final word = ready.length > 1 ? 'готовы' : readyIn(ready.first, 0);
    return '${_capital(list(ready))} $word. $wait$pain';
  }
}
