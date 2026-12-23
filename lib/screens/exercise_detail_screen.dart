import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/catalog_model.dart';
import '../domain/recovery_model.dart';
import '../models/diary_model.dart';
import '../models/exercise.dart';
import '../theme.dart';
import '../widgets/exercise_art.dart';
import '../utils/ru_date.dart';
import '../widgets/progress_chart.dart';
import '../widgets/section_card.dart';
import '../widgets/label_value_row.dart';

class ExerciseDetailScreen extends StatelessWidget {
  final int id;

  const ExerciseDetailScreen({super.key, required this.id});

  // своих видео нет: открываем поиск по названию
  Future<void> _openVideo(BuildContext context, Exercise e) async {
    final uri = Uri.https(
        'www.youtube.com', '/results', {'search_query': '${e.name} техника выполнения'});
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // на телефоне нет ни YouTube, ни браузера
    }
    if (!ok && context.mounted) showMessage(context, 'Не получилось открыть YouTube');
  }

  Future<void> _delete(BuildContext context, Exercise e) async {
    if (!await confirm(context, 'Удалить упражнение?',
            'Записи о нём в дневнике останутся.', 'Удалить') ||
        !context.mounted) {
      return;
    }
    final error = await context.read<CatalogModel>().remove(e.id);
    if (!context.mounted) return;
    error == null ? context.pop() : showMessage(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<CatalogModel>();
    final exercise = model.byId(id); // ищем через модель, а не через mock

    if (exercise == null) {
      // у null два смысла: список ещё грузится или id реально нет
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: model.isLoading
              ? const CircularProgressIndicator()
              : const Text('Упражнение не существует'),
        ),
      );
    }

    final history = context.watch<DiaryModel>().historyOf(exercise.name);
    final maxes = [
      for (final (day, e) in history)
        if (e.bestOneRepMax > 0) (day, e.bestOneRepMax),
    ];
    final working = exercise.secondary.keys.where((m) => exercise.secondary[m]! > 0);
    return Scaffold(
      appBar: AppBar(
        title: Heading(exercise.muscleGroup),
        actions: [
          if (exercise.own)
            IconButton(
              tooltip: 'Удалить упражнение',
              icon: const Icon(LucideIcons.trash2),
              onPressed: () => _delete(context, exercise),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Container(
            height: 300,
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.c.card,
              borderRadius: BorderRadius.circular(24),
            ),
            child: ExerciseArt(
              exercise,
              colors: exercise.isMobility
                  ? {for (final m in exercise.secondary.keys) m: context.c.blue}
                  // чем ярче, тем больше нагрузка
                  : RecoveryModel.loadOf(exercise).map((m, share) => MapEntry(
                      m, Color.lerp(context.c.bodyIdle, context.c.accent, 0.3 + 0.7 * share)!)),
            ),
          ),
          const SizedBox(height: 28),
          Text(exercise.name,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontSize: 26, height: 1.2, fontWeight: FontWeight.w800)),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (exercise.description.isNotEmpty) ...[
                    Text('Описание', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text(exercise.description),
                    const Divider(height: 40),
                  ],
                  Text('Техника', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(exercise.technique.isEmpty ? 'Описания пока нет' : exercise.technique),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () => _openVideo(context, exercise),
                    icon: const Icon(LucideIcons.play),
                    label: const Text('Видео на YouTube'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  LabelValueRow(label: 'Группа мышц', value: exercise.muscleGroup),
                  if (working.isNotEmpty)
                    LabelValueRow(label: 'Также работают', value: working.join(', ')),
                  LabelValueRow(label: 'Оборудование', value: exercise.equipmentLabel),
                  if (!exercise.own)
                    LabelValueRow(label: 'Уровень', value: exercise.levelLabel),
                ],
              ),
            ),
          ),
          if (history.isNotEmpty) ...[
            const SizedBox(height: 24),
            SectionCard(
              title: 'Мой прогресс',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (maxes.length > 1) ...[
                    const Text('Расчётный максимум на 1 повтор'),
                    const SizedBox(height: 12),
                    ProgressChart(points: maxes, unit: 'кг'),
                    const SizedBox(height: 16),
                  ],
                  for (final (day, e) in history.reversed.take(5))
                    LabelValueRow(
                      label: formatRuShort(day),
                      value: e.sets.map((s) => s.label).join(', '),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
