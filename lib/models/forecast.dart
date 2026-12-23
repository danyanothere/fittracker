import '../domain/recovery_learner.dart';
import '../utils/ru_date.dart';

// Прогноз по одной мышце: готовность 0..1 по личной и по общей формуле.
class MuscleForecast {
  final double own;
  final double standard;
  final double pace; // личный множитель, с которым считали
  // Ответ чему-то учит: при разной скорости восстановления прогноз был бы разным.
  // Признак один для обеих формул и ставится до ответа, поэтому никому не подыгрывает.
  final bool telling;

  const MuscleForecast({
    required this.own,
    required this.standard,
    required this.pace,
    required this.telling,
  });

  factory MuscleForecast.fromJson(Map<String, dynamic> j) => MuscleForecast(
        own: (j['own'] as num).toDouble(),
        standard: (j['standard'] as num).toDouble(),
        pace: (j['pace'] as num).toDouble(),
        telling: j['telling'] as bool,
      );

  Map<String, dynamic> toJson() =>
      {'own': own, 'standard': standard, 'pace': pace, 'telling': telling};
}

// Прогноз на утро, записанный до опроса. После ответа не меняется: ни новая
// тренировка задним числом, ни правка опроса его не переписывают.
class DayForecast {
  final DateTime day;
  final DateTime madeAt;
  final Map<String, MuscleForecast> muscles;
  final Set<String>? answer; // первый ответ человека; null: ещё не отвечал

  const DayForecast({
    required this.day,
    required this.madeAt,
    required this.muscles,
    this.answer,
  });

  factory DayForecast.fromJson(Map<String, dynamic> j) => DayForecast(
        day: parseDay(j['date'] as String)!,
        madeAt: DateTime.parse(j['madeAt'] as String),
        muscles: (j['muscles'] as Map<String, dynamic>)
            .map((m, v) => MapEntry(m, MuscleForecast.fromJson(v as Map<String, dynamic>))),
        answer: (j['answer'] as List?)?.cast<String>().toSet(),
      );

  Map<String, dynamic> toJson() => {
        'date': isoDay(day),
        'madeAt': madeAt.toUtc().toIso8601String(),
        'muscles': muscles.map((m, f) => MapEntry(m, f.toJson())),
        'answer': answer?.toList(),
      };

  DayForecast answered(Set<String> sore) =>
      DayForecast(day: day, madeAt: madeAt, muscles: muscles, answer: answer ?? sore);

  List<ForecastCheck> get checks => [
        if (answer case final sore?)
          for (final MapEntry(key: m, value: f) in muscles.entries)
            ForecastCheck(
              day: day,
              muscle: m,
              readiness: f.own,
              expectedSore: f.own < RecoveryLearner.soreBelow,
              standardSore: f.standard < RecoveryLearner.soreBelow,
              sore: sore.contains(m),
              telling: f.telling,
            ),
      ];
}

// Итог по одним и тем же ответам для личной и общей формулы.
class ForecastStats {
  final List<ForecastCheck> checks;
  const ForecastStats(this.checks);

  int _count(bool Function(ForecastCheck) test) => checks.where(test).length;

  int get total => checks.length;
  int get hits => _count((c) => c.hit);
  int get standardHits => _count((c) => c.standardHit);
  // самый простой прогноз: никогда ничего не болит
  int get neverHits => _count((c) => !c.sore);

  int get falseAlarms => _count((c) => c.expectedSore && !c.sore);
  int get standardFalseAlarms => _count((c) => c.standardSore && !c.sore);
  int get missed => _count((c) => !c.expectedSore && c.sore);
  int get standardMissed => _count((c) => !c.standardSore && c.sore);
}

// Таблица для Excel и отчёта. Ни имени, ни почты: только прогнозы и ответы.
String forecastsCsv(List<DayForecast> forecasts, {required String participant}) {
  final days = [...forecasts]..sort((a, b) => a.day.compareTo(b.day));
  String yes(bool v) => v ? '1' : '0';
  final lines = [
    'participant,date,day_number,made_at_utc,muscle,readiness_own,readiness_standard,pace,'
        'expected_sore_own,expected_sore_standard,answered_sore,telling',
    for (final f in days)
      for (final MapEntry(key: m, value: v) in f.muscles.entries)
        [
          participant,
          isoDay(f.day),
          daysBetween(days.first.day, f.day) + 1,
          f.madeAt.toUtc().toIso8601String(),
          m,
          v.own.toStringAsFixed(3),
          v.standard.toStringAsFixed(3),
          v.pace.toStringAsFixed(2),
          yes(v.own < RecoveryLearner.soreBelow),
          yes(v.standard < RecoveryLearner.soreBelow),
          f.answer == null ? '' : yes(f.answer!.contains(m)), // пусто: не ответил
          yes(v.telling),
        ].join(','),
  ];
  return '\uFEFF${lines.join('\r\n')}\r\n'; // метка в начале: Excel поймёт кириллицу
}
