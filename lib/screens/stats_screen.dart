import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/coach.dart';
import '../models/diary_model.dart';
import '../models/today_model.dart';
import '../theme.dart';
import '../utils/ru_date.dart';
import '../widgets/body_figure.dart';
import '../widgets/error_view.dart';
import '../widgets/mascot.dart';
import '../widgets/progress_chart.dart';
import '../widgets/week_goal.dart';

// Прогресс. Главный вопрос экрана: стал ли я сильнее.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    final model = context.watch<DiaryModel>();
    final Widget body;
    if (model.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (model.error != null) {
      body = ErrorView(
        message: model.error!,
        onRetry: () => context.read<DiaryModel>().load(),
      );
    } else {
      body = _content(context, model);
    }
    return Scaffold(appBar: AppBar(title: const Heading('Прогресс')), body: body);
  }

  Widget _content(BuildContext context, DiaryModel model) {
    final progress = model.weightProgress;
    double gain(String name) => progress[name]!.last.$2 / progress[name]!.first.$2;
    // сначала упражнения с самым заметным ростом
    final names = progress.keys.toList()..sort((a, b) => gain(b).compareTo(gain(a)));
    final name = progress.containsKey(_picked) ? _picked : names.firstOrNull;
    final records = model.records;
    final streak = model.weekStreak(now: context.watch<TodayModel>().today);
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        if (name == null)
          const MaxSays('Сделай одно и то же упражнение с весом в двух тренировках, '
              'и я покажу, как ты растёшь.')
        else ...[
          _Growth(name: name, points: progress[name]!),
          if (names.length > 1) ...[
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: names.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => ChoiceChip(
                  label: Text(names[i]),
                  selected: names[i] == name,
                  onSelected: (_) => setState(() => _picked = names[i]),
                ),
              ),
            ),
          ],
        ],
        const SizedBox(height: 40),
        Heading('Эта неделя', style: text.titleLarge),
        const SizedBox(height: 16),
        const WeekGoal(),
        if (streak > 1) ...[
          const SizedBox(height: 12),
          Text('Тренируешься ${plural(streak, 'неделю', 'недели', 'недель')} подряд',
              style: TextStyle(color: context.c.muted)),
        ],
        const SizedBox(height: 40),
        const _Load(),
        if (records.isNotEmpty) ...[
          const SizedBox(height: 40),
          Heading('Личные рекорды', style: text.titleLarge),
          const SizedBox(height: 8),
          for (final r in records.take(5))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.name, style: text.titleMedium),
                        Text(formatRuShort(r.day),
                            style: text.bodySmall?.copyWith(color: context.c.muted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(r.set.label, style: text.titleLarge),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

// Главный результат: насколько вырос рабочий вес и за какое время.
class _Growth extends StatelessWidget {
  final String name;
  final List<(DateTime, double)> points;
  const _Growth({required this.name, required this.points});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final diff = points.last.$2 - points.first.$2;
    final days = daysBetween(points.first.$1, points.last.$1);
    final period = days < 14
        ? plural(days, 'день', 'дня', 'дней')
        : plural((days / 7).round(), 'неделю', 'недели', 'недель');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          diff == 0
              ? '${formatWeight(points.last.$2)} кг'
              : '${diff > 0 ? '+' : '−'}${formatWeight(diff.abs())} кг',
          style: text.displayMedium?.copyWith(color: diff > 0 ? context.c.accent : null),
        ),
        const SizedBox(height: 4),
        Text(name, style: text.titleMedium),
        Text(diff == 0 ? 'Вес держится $period' : 'Рабочий вес за $period',
            style: TextStyle(color: context.c.muted)),
        const SizedBox(height: 16),
        ProgressChart(points: points, unit: 'кг'),
      ],
    );
  }
}

// Нагрузка за 7 дней на манекене: чем ближе к норме, тем ярче мышца.
// По этой же норме движок выбирает мышцы дня.
class _Load extends StatelessWidget {
  const _Load();

  @override
  Widget build(BuildContext context) {
    final volume = context.watch<TodayModel>().weeklyVolume();
    if (volume.isEmpty) return const SizedBox();
    final text = Theme.of(context).textTheme;
    double share(String m) => (volume[m]!.$1 / volume[m]!.$2).clamp(0.0, 1.0);
    final idle = [
      for (final m in volume.keys)
        if (volume[m]!.$1.round() == 0) m,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Heading('Нагрузка за 7 дней', style: text.titleLarge),
        const SizedBox(height: 4),
        Text(
          idle.length == volume.length
              ? 'Пока пусто: чем больше подходов, тем ярче мышца'
              : idle.isEmpty
                  ? 'Чем ярче мышца, тем ближе она к норме'
                  : 'Ещё без нагрузки: ${Coach.list(idle)}',
          style: TextStyle(color: context.c.muted),
        ),
        const SizedBox(height: 24),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: BodyFigure(colors: {
              for (final m in volume.keys)
                if (share(m) > 0)
                  m: Color.lerp(context.c.bodyIdle, context.c.accent, 0.2 + 0.8 * share(m))!,
            }),
          ),
        ),
        const SizedBox(height: 24),
        for (final row in [volume.entries.take(3), volume.entries.skip(3)])
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                for (final MapEntry(key: m, value: (done, target)) in row)
                  Expanded(
                    child: Column(
                      children: [
                        Text('${done.round()} из ${target.round()}', style: text.titleLarge),
                        Text(m, style: TextStyle(color: context.c.muted)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
