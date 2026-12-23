import '../utils/ru_date.dart';

// Один подход: вес и повторы либо время.
class SetEntry {
  final double weight;
  final int reps;
  final int seconds;

  const SetEntry({this.weight = 0, this.reps = 0, this.seconds = 0});

  factory SetEntry.fromJson(Map<String, dynamic> j) => SetEntry(
        weight: (j['weight'] as num?)?.toDouble() ?? 0,
        reps: (j['reps'] as num?)?.toInt() ?? 0,
        seconds: (j['seconds'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {'weight': weight, 'reps': reps, 'seconds': seconds};

  String get label {
    if (seconds > 0) return '$seconds с';
    if (weight > 0) return '${formatWeight(weight)} кг × $reps';
    return '$reps повт.';
  }

  // расчётный максимум на 1 повтор, формула Эпли; после 12 повторов она врёт
  double get oneRepMax =>
      weight <= 0 || reps <= 0 || reps > 12 ? 0 : (reps == 1 ? weight : weight * (1 + reps / 30));
}

// Упражнение внутри тренировки со всеми выполненными подходами.
class ExerciseEntry {
  final int exerciseId;
  final String name;
  final String muscleGroup;
  final List<SetEntry> sets;

  const ExerciseEntry({
    required this.exerciseId,
    required this.name,
    required this.muscleGroup,
    required this.sets,
  });

  factory ExerciseEntry.fromJson(Map<String, dynamic> j) => ExerciseEntry(
        exerciseId: j['exerciseId'] as int? ?? 0,
        name: j['name'] as String,
        muscleGroup: j['muscleGroup'] as String? ?? '',
        sets: (j['sets'] as List? ?? const [])
            .map((s) => SetEntry.fromJson(s as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        'name': name,
        'muscleGroup': muscleGroup,
        'sets': sets.map((s) => s.toJson()).toList(),
      };

  double get volume => sets.fold(0, (sum, s) => sum + s.weight * s.reps);
  double get bestOneRepMax =>
      sets.fold(0, (best, s) => s.oneRepMax > best ? s.oneRepMax : best);
}

// Доменная модель тренировки. id < 0: ещё не отправлена на сервер.
class WorkoutSession {
  final int id;
  final String? clientId; // защита от дублей при повторной отправке
  final DateTime day;
  final List<ExerciseEntry> entries;
  final List<String> exercises; // только названия (старые записи без подходов)
  final int durationMin;
  final String notes;
  final int? rpe; // субъективная тяжесть 1..10
  final String source; // daily: по плану дня, manual: своя

  WorkoutSession({
    required this.id,
    this.clientId,
    required this.day,
    this.entries = const [],
    List<String>? exercises,
    required this.durationMin,
    this.notes = '',
    this.rpe,
    this.source = 'manual',
  }) : exercises = exercises ?? [for (final e in entries) e.name];

  WorkoutSession copyWith({int? id, String? clientId}) => WorkoutSession(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        day: day,
        entries: entries,
        exercises: exercises,
        durationMin: durationMin,
        notes: notes,
        rpe: rpe,
        source: source,
      );

  factory WorkoutSession.fromJson(Map<String, dynamic> j) => WorkoutSession(
        id: j['id'] as int,
        clientId: j['clientId'] as String?,
        day: parseDay(j['date'] as String? ?? '') ??
            parseDay(j['createdAt'] as String? ?? '') ??
            DateTime(1970),
        entries: (j['entries'] as List? ?? const [])
            .map((e) => ExerciseEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
        exercises: (j['exercises'] as List? ?? const []).cast<String>().toList(),
        durationMin: (j['durationMin'] as num?)?.toInt() ?? 0,
        notes: j['notes'] as String? ?? '',
        rpe: j['rpe'] as int?,
        source: j['source'] as String? ?? 'manual',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'clientId': clientId,
        'date': isoDay(day),
        'entries': entries.map((e) => e.toJson()).toList(),
        'exercises': exercises,
        'durationMin': durationMin,
        'notes': notes,
        'rpe': rpe,
        'source': source,
      };

  bool get isPending => id < 0;
  double get volume => entries.fold(0, (sum, e) => sum + e.volume);
  int get setCount => entries.fold(0, (sum, e) => sum + e.sets.length);

  // растяжка в день отдыха не считается силовой тренировкой
  bool get isRecovery =>
      entries.isNotEmpty && entries.every((e) => e.muscleGroup == 'Мобильность');
}
