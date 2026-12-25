import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../domain/coach.dart';
import '../domain/recovery_learner.dart';
import '../data/token_store.dart';
import '../models/exercise.dart';
import '../models/forecast.dart';
import '../models/profile_model.dart';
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
    final stats = context.watch<TodayModel>().accuracy();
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
                      stats.total == 0
                          ? 'Макс учится по твоим ответам'
                          : 'Прогноз совпал ${stats.hits} из ${stats.total}',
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

  Future<void> _export(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final forecasts = context.read<ProfileModel>().forecasts;
    final demo = context.read<ProfileModel>().isDemo;
    // номер вместо имени; демо в таблице не спутать с человеком
    final id = demo ? 'DEMO' : 'U${await TokenStore().userId()}';
    final csv = forecastsCsv(forecasts, participant: id);
    try {
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(utf8.encode(csv), mimeType: 'text/csv')],
        fileNameOverrides: ['fittrack_$id.csv'],
      ));
    } catch (e) {
      debugPrint('Выгрузка: $e');
      messenger.showSnackBar(const SnackBar(content: Text('Не получилось выгрузить таблицу')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = context.watch<TodayModel>();
    final r = today.learning;
    final stats = today.accuracy();
    final all = today.accuracy(tellingOnly: false);
    final plans = today.comparePlans();
    final text = Theme.of(context).textTheme;
    final muted = TextStyle(color: context.c.muted);
    return Scaffold(
      appBar: AppBar(title: const Heading('Твоё тело')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          if (context.watch<ProfileModel>().isDemo) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Демо-данные. Человека и его ответы смоделировала программа, '
                    'это не проверка на людях.', style: text.titleSmall),
              ),
            ),
            const SizedBox(height: 24),
          ],
          MaxSays(Coach.learning(r)),
          const SizedBox(height: 32),
          if (stats.total == 0)
            Text(
              'Журнал начнётся с первого утреннего опроса после тренировки.',
              style: muted,
            )
          else ...[
            Text('${stats.hits} из ${stats.total}',
                style: text.displayMedium?.copyWith(color: context.c.accent)),
            Text('прогнозов совпало с твоими ответами', style: text.titleMedium),
            const SizedBox(height: 4),
            Text('Считаем только дни, когда ответ не был ясен заранее', style: muted),
            const SizedBox(height: 24),
            _Compare('Совпало', stats.hits, stats.standardHits, header: true),
            _Compare('Ждал боль зря', stats.falseAlarms, stats.standardFalseAlarms),
            _Compare('Пропустил боль', stats.missed, stats.standardMissed),
            const SizedBox(height: 16),
            Text(
              'Если всегда отвечать «не болит», совпало бы ${stats.neverHits} из ${stats.total}.\n'
              'Во все дни после нагрузки: лично ${all.hits}, по общей ${all.standardHits} из ${all.total}.',
              style: muted,
            ),
          ],
          if (r.pace.isNotEmpty && plans != null) ...[
            const SizedBox(height: 40),
            Heading('Что это меняет сегодня', style: text.titleLarge),
            const SizedBox(height: 8),
            Text(Coach.difference(plans.own, plans.standard)),
          ],
          if (r.answers.isNotEmpty) ...[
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
          ],
          if (all.total > 0) ...[
            const SizedBox(height: 32),
            Heading('Прогноз и факт', style: text.titleLarge),
            const SizedBox(height: 8),
            for (final c in all.checks.reversed.take(12)) _CheckRow(c),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () => _export(context),
              icon: const Icon(LucideIcons.share),
              label: const Text('Выгрузить таблицу'),
            ),
            const SizedBox(height: 8),
            Text('В таблице только прогнозы и ответы, без имени и почты.',
                style: text.bodySmall?.copyWith(color: context.c.muted)),
          ],
          const SizedBox(height: 32),
          Text(
            'Прогноз записывается перед опросом. После ответа его уже не изменить, '
            'даже если добавить тренировку задним числом. Боль в мышцах показывает восстановление '
            'только примерно, это не медицинская оценка.',
            style: text.bodySmall?.copyWith(color: context.c.muted),
          ),
        ],
      ),
    );
  }
}

// Одна строка сравнения: личный прогноз и общая формула на тех же ответах.
class _Compare extends StatelessWidget {
  final String label;
  final int own;
  final int standard;
  final bool header;
  const _Compare(this.label, this.own, this.standard, {this.header = false});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final small = text.bodySmall?.copyWith(color: context.c.muted);
    Widget cell(String s, TextStyle? style) =>
        SizedBox(width: 76, child: Text(s, textAlign: TextAlign.end, style: style));
    return Column(
      children: [
        if (header)
          Row(children: [const Spacer(), cell('твоя', small), cell('общая', small)]),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(child: Text(label)),
              cell('$own', text.titleMedium?.copyWith(color: context.c.accent)),
              cell('$standard', text.titleMedium),
            ],
          ),
        ),
      ],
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
