import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/diary_model.dart';
import '../theme.dart';
import '../widgets/mascot.dart';
import '../utils/ru_date.dart';
import '../widgets/session_card.dart';
import '../widgets/training_heatmap.dart';
import '../widgets/error_view.dart';

class DiaryScreen extends StatelessWidget {
  const DiaryScreen({super.key});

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
    } else if (model.sessions.isEmpty) {
      body = const Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(40, 24, 40, 96),
          child: Column(
            children: [
              Mascot(MascotPose.strong, height: 200),
              SizedBox(height: 24),
              Text('Здесь появятся тренировки. Начни с плана на экране «Сегодня» '
                  'или добавь свою.', textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: () => context.read<DiaryModel>().load(),
        child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
        itemCount: model.sessions.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (context, index) {
          if (index == 0) return _Activity(model: model);
          final session = model.sessions[index - 1];
          return Dismissible(
            key: ValueKey(session.id), // идентичность из данных, не UniqueKey
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 24),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(LucideIcons.trash2),
            ),
            confirmDismiss: (_) => _confirmDelete(context, session.id),
            child: SessionCard(
              session: session,
              onTap: () => context.push('/diary/${session.id}'),
            ),
          );
        },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Heading('Дневник'),
      ),
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/diary/new'),
        icon: const Icon(LucideIcons.plus),
        label: const Text('Своя'),
      ),
    );
  }

  // диалог подтверждения -> удаление через модель -> исчезает из всех экранов
  Future<bool> _confirmDelete(BuildContext context, int id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Удалить тренировку?'),
        content: const Text('Запись будет удалена из дневника.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Нет'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return false;
    final error = await context.read<DiaryModel>().remove(id);
    if (!context.mounted) return false;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return false; // авария: данные остаются
    }
    return true; // удалено из модели -> карточку можно убрать
  }
}

// Карта активности и общий итог над списком записей.
class _Activity extends StatelessWidget {
  final DiaryModel model;
  const _Activity({required this.model});

  void _open(BuildContext context, DateTime day) {
    final session = model.sessions.firstWhere((s) => daysBetween(s.day, day) == 0);
    context.push('/diary/${session.id}');
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TrainingHeatmap(days: model.trainingDays, onTap: (d) => _open(context, d)),
            const SizedBox(height: 16),
            Text(
              [
                plural(model.count, 'тренировка', 'тренировки', 'тренировок'),
                '${(model.totalMinutes / 60).toStringAsFixed(1)} ч',
                if (model.totalVolume > 0)
                  'поднято ${(model.totalVolume / 1000).toStringAsFixed(1)} т',
              ].join(', '),
              style: TextStyle(color: context.c.muted),
            ),
          ],
        ),
      );
}
