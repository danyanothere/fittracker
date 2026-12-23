import '../utils/ru_date.dart';

enum BodyMetric {
  weight('Вес', 'кг', 30, 300),
  waist('Талия', 'см', 40, 200),
  chest('Грудь', 'см', 50, 200),
  hips('Бёдра', 'см', 50, 200),
  arm('Рука', 'см', 15, 80),
  thigh('Нога', 'см', 25, 120);

  const BodyMetric(this.label, this.unit, this.min, this.max);
  final String label;
  final String unit;
  final double min;
  final double max;
}

// Замеры за один день. Чего не мерил, того в [values] нет.
class Measurement {
  final DateTime day;
  final Map<BodyMetric, double> values;
  const Measurement(this.day, this.values);

  factory Measurement.fromJson(Map<String, dynamic> j) => Measurement(
        DateTime.parse(j['date'] as String),
        {
          for (final m in BodyMetric.values)
            if (j[m.name] != null) m: (j[m.name] as num).toDouble(),
        },
      );

  Map<String, dynamic> toJson() => {
        'date': isoDay(day),
        for (final e in values.entries) e.key.name: e.value,
      };
}

// точки для графика, от старых к новым
List<(DateTime, double)> metricPoints(List<Measurement> items, BodyMetric metric) => [
      for (final m in items)
        if (m.values[metric] != null) (m.day, m.values[metric]!),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
