import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../domain/coach.dart';
import '../domain/recovery_learner.dart';
import '../models/exercise.dart';
import '../models/today_model.dart';
import '../theme.dart';
import '../utils/ru_date.dart';
import '../widgets/mascot.dart';
import '../widgets/ui.dart';

// Вход на экран обучения: сколько прогнозов совпало.
class LearningTile extends StatelessWidget {
  const LearningTile({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.watch<TodayModel>().learning;
    return Pressable(
      onTap: () => context.push('/today/learning'),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Как восстанавливаешься ты',
                        style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      r.checks.isEmpty
                          ? 'Макс учится по твоим ответам'
                          : 'Прогноз совпал ${r.hits} из ${r.checks.length}',
                      style: TextStyle(color: context.c.muted),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronRight, color: context.c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

// Прогноз против ответов: насколько точно приложение знает человека.
class LearningScreen extends StatelessWidget {
  const LearningScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final r = context.watch<TodayModel>().learning;
    final text = Theme.of(context).textTheme;
    final muted = TextStyle(color: context.c.muted);
    return Scaffold(
      appBar: AppBar(title: const Heading('Твоё тело')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          MaxSays(Coach.learning(r)),
          if (r.checks.isNotEmpty) ...[
            const SizedBox(height: 32),
            Text('${r.hits} из ${r.checks.length}',
                style: text.displayMedium?.copyWith(color: context.c.accent)),
            Text('прогнозов совпало с твоими ответами', style: text.titleMedium),
            const SizedBox(height: 4),
            Text('По общей формуле было бы ${r.standardHits} из ${r.checks.length}', style: muted),
            const SizedBox(height: 40),
            Heading('Скорость восстановления', style: text.titleLarge),
            const SizedBox(height: 8),
            for (final m in trackedMuscles)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 88, child: Text(m, style: text.titleMedium)),
                    Expanded(
                      child: r.pace.containsKey(m)
                          ? Text(Coach.pace(m, r.percent(m)))
                          : Text('ответов ${r.answers[m] ?? 0} из ${RecoveryLearner.minAnswers}',
                              style: muted),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 32),
            Heading('Прогноз и факт', style: text.titleLarge),
            const SizedBox(height: 8),
            for (final c in r.checks.reversed.take(12)) _CheckRow(c),
          ],
          const SizedBox(height: 32),
          Text(
            'Каждый прогноз сделан до твоего ответа. Боль в мышцах показывает восстановление '
            'только примерно, это не медицинская оценка.',
            style: text.bodySmall?.copyWith(color: context.c.muted),
          ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  final ForecastCheck check;
  const _CheckRow(this.check);

  static String _word(bool sore) => sore ? 'болит' : 'не болит';

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${check.muscle}, ${formatRuShort(check.day)}',
                      style: Theme.of(context).textTheme.titleMedium),
                  Text('Прогноз: ${_word(check.expectedSore)}. Ответ: ${_word(check.sore)}',
                      style: TextStyle(color: context.c.muted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(check.hit ? LucideIcons.check : LucideIcons.x,
                color: check.hit ? context.c.accent : context.c.tired,
                semanticLabel: check.hit ? 'совпало' : 'не совпало'),
          ],
        ),
      );
}
