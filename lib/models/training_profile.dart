import '../utils/ru_date.dart';

enum Goal {
  strength('Сила'),
  muscle('Набор мышц'),
  fatloss('Снижение веса'),
  endurance('Выносливость'),
  health('Здоровье и форма');

  const Goal(this.label);
  final String label;
}

enum EquipmentSet {
  none('Без оборудования'),
  dumbbells('Гантели дома'),
  gym('Тренажёрный зал');

  const EquipmentSet(this.label);
  final String label;

  bool allows(String equipment) => switch (this) {
        EquipmentSet.none => equipment == 'none',
        EquipmentSet.dumbbells => equipment == 'none' || equipment == 'dumbbell',
        EquipmentSet.gym => true,
      };
}

// Другой спорт и то, чем он нагружает мышцы (в эквиваленте силовых подходов).
enum Sport {
  none('Нет', {}),
  football('Футбол', {'Ноги': 7, 'Кор': 2}),
  basketball('Баскетбол', {'Ноги': 6, 'Плечи': 2, 'Кор': 2}),
  volleyball('Волейбол', {'Ноги': 5, 'Плечи': 4, 'Кор': 2}),
  tennis('Теннис', {'Ноги': 4, 'Плечи': 4, 'Руки': 3, 'Кор': 3}),
  hockey('Хоккей', {'Ноги': 7, 'Кор': 3, 'Руки': 2}),
  wrestling('Борьба', {'Спина': 5, 'Ноги': 4, 'Кор': 4, 'Руки': 3, 'Плечи': 3}, 'турнир'),
  boxing('Бокс', {'Плечи': 6, 'Кор': 4, 'Руки': 4, 'Ноги': 3}, 'бой'),
  mma('ММА', {'Плечи': 5, 'Ноги': 4, 'Кор': 4, 'Спина': 3, 'Руки': 3}, 'бой'),
  karate('Карате', {'Ноги': 6, 'Кор': 4, 'Плечи': 2}, 'турнир'),
  running('Бег', {'Ноги': 7, 'Кор': 1}, 'старт'),
  swimming('Плавание', {'Спина': 5, 'Плечи': 5, 'Руки': 2, 'Кор': 2}, 'старт'),
  cycling('Велоспорт', {'Ноги': 7, 'Кор': 1}, 'старт'),
  skiing('Лыжи', {'Ноги': 6, 'Кор': 3}, 'старт'),
  rowing('Гребля', {'Спина': 6, 'Ноги': 5, 'Руки': 3, 'Кор': 3}, 'старт'),
  climbing('Скалолазание', {'Спина': 6, 'Руки': 6, 'Кор': 3, 'Плечи': 2}, 'турнир'),
  gymnastics('Гимнастика', {'Плечи': 5, 'Кор': 5, 'Руки': 3, 'Спина': 3}, 'турнир'),
  dance('Танцы', {'Ноги': 5, 'Кор': 2}, 'турнир'),
  other('Другой', {'Ноги': 4, 'Кор': 3, 'Спина': 2, 'Плечи': 2}, 'турнир');

  const Sport(this.label, this.load, [this.event = 'матч']);
  final String label;
  final Map<String, double> load; // оценка, а не измерение
  final String event; // как называется главный день: матч, бой, старт, турнир

  String get eventOf => event == 'бой' ? 'боя' : '$eventа'; // «день матча»
  String get eventTitle => event[0].toUpperCase() + event.substring(1);

  // мышцы, которые должны быть свежими к матчу
  Set<String> get keyMuscles =>
      {for (final e in load.entries) if (e.value >= 4) e.key};
}

enum Sex {
  male('Мужчина'),
  female('Женщина');

  const Sex(this.label);
  final String label;
}

class TrainingProfile {
  final Sex sex;
  final Goal goal;
  final EquipmentSet equipment;
  final Sport sport;
  final int level; // 1..3
  final int daysPerWeek;
  final int heightCm;
  final int birthYear;
  final double weightKg;

  const TrainingProfile({
    this.sex = Sex.male,
    this.goal = Goal.health,
    this.equipment = EquipmentSet.none,
    this.sport = Sport.none,
    this.level = 1,
    this.daysPerWeek = 3,
    this.heightCm = 175,
    this.birthYear = 2000,
    this.weightKg = 70,
  });

  factory TrainingProfile.fromJson(Map<String, dynamic> j) => TrainingProfile(
        // анкеты, заполненные до появления этого вопроса, идут без пола
        sex: Sex.values.asNameMap()[j['sex']] ?? Sex.male,
        goal: Goal.values.asNameMap()[j['goal']] ?? Goal.health,
        equipment: EquipmentSet.values.asNameMap()[j['equipment']] ?? EquipmentSet.none,
        sport: Sport.values.asNameMap()[j['sport']] ?? Sport.none,
        level: j['level'] as int,
        daysPerWeek: j['daysPerWeek'] as int,
        heightCm: j['heightCm'] as int,
        birthYear: j['birthYear'] as int,
        weightKg: (j['weightKg'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {
        'sex': sex.name,
        'goal': goal.name,
        'equipment': equipment.name,
        'sport': sport.name,
        'level': level,
        'daysPerWeek': daysPerWeek,
        'heightCm': heightCm,
        'birthYear': birthYear,
        'weightKg': weightKg,
      };

  String get levelLabel => const ['Новичок', 'Средний', 'Опытный'][level - 1];
}

// Самочувствие на день: по нему план становится легче или тяжелее.
class CheckIn {
  final DateTime day;
  final int sleep; // 1..5
  final int energy; // 1..5
  final Set<String> sore; // какие мышцы болят
  final int minutes; // сколько времени есть

  const CheckIn({
    required this.day,
    this.sleep = 4,
    this.energy = 4,
    this.sore = const {},
    this.minutes = 45,
  });

  factory CheckIn.fromJson(Map<String, dynamic> j) => CheckIn(
        day: parseDay(j['date'] as String)!,
        sleep: j['sleep'] as int,
        energy: j['energy'] as int,
        sore: (j['sore'] as List).cast<String>().toSet(),
        minutes: j['minutes'] as int,
      );

  Map<String, dynamic> toJson() => {
        'date': isoDay(day),
        'sleep': sleep,
        'energy': energy,
        'sore': sore.toList(),
        'minutes': minutes,
      };

  double get readiness => (sleep + energy) / 2;
}

// Матч или тренировка по другому спорту.
class SportEvent {
  final int id;
  final DateTime day;
  final bool isMatch;
  final String title;
  final int intensity; // 1..3

  const SportEvent({
    required this.id,
    required this.day,
    required this.isMatch,
    this.title = '',
    this.intensity = 2,
  });

  factory SportEvent.fromJson(Map<String, dynamic> j) => SportEvent(
        id: j['id'] as int,
        day: parseDay(j['date'] as String)!,
        isMatch: j['kind'] == 'match',
        title: j['title'] as String? ?? '',
        intensity: j['intensity'] as int? ?? 2,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': isoDay(day),
        'kind': isMatch ? 'match' : 'training',
        'title': title,
        'intensity': intensity,
      };

  String get label => title.isNotEmpty ? title : (isMatch ? 'Матч' : 'Тренировка');

  // доля от полной нагрузки спорта: тренировка легче матча
  double get loadFactor =>
      (isMatch ? 1.0 : 0.6) * const [0.7, 1.0, 1.3][intensity.clamp(1, 3) - 1];
}
