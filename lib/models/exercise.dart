// Доменная модель упражнения. Поля нагрузки читает движок рекомендаций.
enum Measure { weight, reps, time }

class Exercise {
  final int id;
  final String name;
  final String muscleGroup;
  final String description;
  final String technique;
  final String equipment; // none | dumbbell | barbell | machine | bar
  final int level; // 1..3
  final Map<String, double> secondary; // доля нагрузки на другие мышцы
  final Measure measure;
  final bool compound;
  final double startRatio; // стартовый вес в долях от веса тела
  final bool own; // добавил сам пользователь

  const Exercise({
    required this.id,
    required this.name,
    required this.muscleGroup,
    this.description = '',
    this.technique = '',
    this.equipment = 'none',
    this.level = 1,
    this.secondary = const {},
    this.measure = Measure.reps,
    this.compound = false,
    this.startRatio = 0,
    this.own = false,
  });

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
        id: j['id'] as int,
        name: j['name'] as String,
        muscleGroup: j['muscleGroup'] as String? ?? '',
        description: j['description'] as String? ?? '',
        technique: j['technique'] as String? ?? '',
        equipment: j['equipment'] as String? ?? 'none',
        level: j['level'] as int? ?? 1,
        secondary: (j['secondary'] as Map<String, dynamic>? ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toDouble())),
        measure: Measure.values.asNameMap()[j['measure']] ?? Measure.reps,
        compound: j['compound'] as bool? ?? false,
        startRatio: (j['startRatio'] as num?)?.toDouble() ?? 0,
        own: j['own'] as bool? ?? false,
      );

  // нужен для офлайн-кэша справочника
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'muscleGroup': muscleGroup,
        'description': description,
        'technique': technique,
        'equipment': equipment,
        'level': level,
        'secondary': secondary,
        'measure': measure.name,
        'compound': compound,
        'startRatio': startRatio,
        'own': own,
      };

  bool get isMobility => muscleGroup == mobilityGroup;

  String get equipmentLabel => equipmentLabels[equipment] ?? 'Не нужно';

  String get levelLabel => switch (level) {
        1 => 'Новичок',
        2 => 'Средний',
        _ => 'Опытный',
      };
}

const equipmentLabels = {
  'none': 'Не нужно',
  'dumbbell': 'Гантели',
  'barbell': 'Штанга',
  'machine': 'Тренажёр',
  'bar': 'Турник или брусья',
};

const mobilityGroup = 'Мобильность';
const fullBodyGroup = 'Всё тело';

// группы, по которым считается восстановление
const trackedMuscles = ['Ноги', 'Грудь', 'Спина', 'Плечи', 'Руки', 'Кор'];

const muscleGroups = ['Все', ...trackedMuscles, fullBodyGroup, mobilityGroup];
