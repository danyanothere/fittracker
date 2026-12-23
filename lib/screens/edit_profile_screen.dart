import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/profile_model.dart';
import '../models/exercise.dart';
import '../models/training_profile.dart';
import '../theme.dart';
import '../widgets/body_figure.dart';
import '../widgets/section_card.dart';
import '../widgets/ui.dart';

// Анкета для плана. При первом входе идёт по шагам, один вопрос на экран,
// из профиля открывается целиком.
class EditProfileScreen extends StatefulWidget {
  final bool onboarding;
  const EditProfileScreen({super.key, this.onboarding = false});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TrainingProfile _old =
      context.read<ProfileModel>().profile ?? const TrainingProfile();
  // при первом входе пол не выбран: угадывать его нельзя
  late Sex? _sex = widget.onboarding ? null : _old.sex;
  late Goal _goal = _old.goal;
  late EquipmentSet _equipment = _old.equipment;
  late Sport _sport = _old.sport;
  late int _level = _old.level;
  late int _days = _old.daysPerWeek;
  late double _height = _old.heightCm.toDouble();
  late double _weight = _old.weightKg;
  late double _birth = _old.birthYear.toDouble();
  final _pages = PageController();
  int _step = 0;
  bool _busy = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final error = await context.read<ProfileModel>().saveProfile(TrainingProfile(
          sex: _sex ?? Sex.male,
          goal: _goal,
          equipment: _equipment,
          sport: _sport,
          level: _level,
          daysPerWeek: _days,
          heightCm: _height.toInt(),
          birthYear: _birth.toInt(),
          weightKg: _weight,
        ));
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showMessage(context, error);
    } else if (!widget.onboarding) {
      context.pop();
    }
  }

  static const _sportIcons = {
    Sport.none: LucideIcons.ban,
    Sport.football: Icons.sports_soccer,
    Sport.basketball: Icons.sports_basketball,
    Sport.volleyball: Icons.sports_volleyball,
    Sport.tennis: Icons.sports_tennis,
    Sport.hockey: Icons.sports_hockey,
    Sport.wrestling: Icons.sports_kabaddi,
    Sport.boxing: Icons.sports_mma,
    Sport.mma: Icons.front_hand,
    Sport.karate: Icons.sports_martial_arts,
    Sport.running: Icons.directions_run,
    Sport.swimming: Icons.pool,
    Sport.cycling: Icons.directions_bike,
    Sport.skiing: Icons.downhill_skiing,
    Sport.rowing: Icons.rowing,
    Sport.climbing: LucideIcons.mountain,
    Sport.gymnastics: Icons.sports_gymnastics,
    Sport.dance: LucideIcons.music,
    Sport.other: LucideIcons.medal,
  };

  void _go(int step) {
    setState(() => _step = step);
    _pages.animateToPage(step,
        duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
  }

  Widget _tiles<T>(List<(T, String, String?, IconData)> options, T value, ValueChanged<T> set) =>
      Column(
        children: [
          for (final (v, title, subtitle, icon) in options)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ChoiceTile(
                icon: icon,
                title: title,
                subtitle: subtitle,
                selected: v == value,
                onTap: () => setState(() => set(v)),
              ),
            ),
        ],
      );

  Widget _stepper(double value, double step, double min, double max, String unit,
          ValueChanged<double> set, {bool decimal = false}) =>
      Card(
        margin: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: BigStepper(
            value: value,
            step: step,
            min: min,
            max: max,
            unit: unit,
            decimal: decimal,
            size: 34,
            onChanged: (v) => setState(() => set(v)),
          ),
        ),
      );

  // манекен в приложении будет таким же
  Widget _sexCards() => Row(
        children: [
          for (final s in Sex.values) ...[
            if (s != Sex.values.first) const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                selected: _sex == s,
                child: Pressable(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _sex = s);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.fromLTRB(12, 24, 12, 20),
                    decoration: BoxDecoration(
                      color: _sex == s ? context.c.high : context.c.card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                          color: _sex == s ? context.c.accent : Colors.transparent, width: 2),
                    ),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 250,
                          child: BodyFigure(
                            sex: s,
                            view: BodyView.front,
                            colors: {
                              if (_sex == s)
                                for (final m in trackedMuscles) m: context.c.accent,
                            },
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(s.label, style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      );

  List<(String, Widget)> get _questions => [
        ('Кто тренируется?', _sexCards()),
        (
          'Какая цель?',
          _tiles(const [
            (Goal.muscle, 'Набор мышц', 'Больше подходов, 8-12 повторов', LucideIcons.dumbbell),
            (Goal.strength, 'Сила', 'Тяжелее вес, меньше повторов', LucideIcons.zap),
            (Goal.fatloss, 'Снижение веса', 'Короткий отдых, выше темп', LucideIcons.flame),
            (Goal.endurance, 'Выносливость', 'Много повторов, лёгкий вес', LucideIcons.footprints),
            (Goal.health, 'Здоровье и форма', 'Ровная нагрузка на всё тело', LucideIcons.heartPulse),
          ], _goal, (v) => _goal = v),
        ),
        (
          'Какой опыт?',
          _tiles(const [
            (1, 'Новичок', 'Меньше полугода', LucideIcons.signalLow),
            (2, 'Средний', 'От полугода до двух лет', LucideIcons.signalMedium),
            (3, 'Опытный', 'Больше двух лет', LucideIcons.signalHigh),
          ], _level, (v) => _level = v),
        ),
        (
          'Где тренируешься?',
          _tiles(const [
            (EquipmentSet.gym, 'Тренажёрный зал', 'Штанга, гантели, тренажёры', LucideIcons.building2),
            (EquipmentSet.dumbbells, 'Дома с гантелями', null, LucideIcons.house),
            (EquipmentSet.none, 'Без оборудования', 'Только вес тела', LucideIcons.personStanding),
          ], _equipment, (v) => _equipment = v),
        ),
        (
          'Сколько силовых в неделю?',
          _stepper(_days.toDouble(), 1, 1, 7, 'в неделю', (v) => _days = v.round()),
        ),
        (
          'Есть другой спорт?',
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Перед важным днём план побережёт мышцы, которые там работают.',
                  style: TextStyle(color: context.c.muted)),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final s in Sport.values)
                    ChoicePill(
                      icon: _sportIcons[s]!,
                      title: s.label,
                      selected: s == _sport,
                      onTap: () => setState(() => _sport = s),
                    ),
                ],
              ),
            ],
          ),
        ),
        (
          'Немного о теле',
          Column(
            children: [
              _stepper(_weight, 1, 30, 300, 'кг', (v) => _weight = v, decimal: true),
              _stepper(_height, 1, 100, 250, 'см', (v) => _height = v.roundToDouble()),
              _stepper(_birth, 1, 1920, DateTime.now().year - 10.0, 'год рождения',
                  (v) => _birth = v.roundToDouble()),
            ],
          ),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final questions = _questions;
    if (!widget.onboarding) {
      return Scaffold(
        appBar: AppBar(title: const Heading('Анкета')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          children: [
            for (final (title, body) in questions) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 32, 4, 16),
                child: Heading(title, style: text.titleLarge),
              ),
              body,
            ],
          ],
        ),
        bottomNavigationBar: _bottom('Сохранить', _save),
      );
    }
    final last = _step == questions.length - 1;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _go(_step - 1);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: _step == 0
              ? null
              : IconButton(
                  tooltip: 'Назад',
                  onPressed: () => _go(_step - 1),
                  icon: const Icon(LucideIcons.arrowLeft)),
          title: TweenAnimationBuilder<double>(
            tween: Tween(end: (_step + 1) / questions.length),
            duration: const Duration(milliseconds: 380),
            builder: (_, v, _) => Padding(
              padding: const EdgeInsets.only(right: 20),
              child: LinearProgressIndicator(
                  value: v, minHeight: 10, borderRadius: BorderRadius.circular(5)),
            ),
          ),
        ),
        body: PageView(
          controller: _pages,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final (title, body) in questions)
              ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 32),
                    child: Heading(title, style: text.headlineMedium),
                  ),
                  body,
                ],
              ),
          ],
        ),
        bottomNavigationBar:
            _bottom(last ? 'Составить план' : 'Дальше',
                _sex == null ? null : last ? _save : () => _go(_step + 1)),
      ),
    );
  }

  Widget _bottom(String label, VoidCallback? onPressed) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _busy ? null : onPressed,
            child: Text(_busy ? 'Сохраняем' : label),
          ),
        ),
      );
}
