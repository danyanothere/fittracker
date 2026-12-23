import 'package:flutter/material.dart';
import '../theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/diary_model.dart';
import '../utils/ru_date.dart';
import '../widgets/label_value_row.dart';
import '../widgets/section_card.dart';

class SessionDetailScreen extends StatelessWidget {
  final int id;
  const SessionDetailScreen({super.key, required this.id});

  Future<void> _delete(BuildContext context) async {
    final ok = await confirm(
        context, 'Удалить тренировку?', 'Запись исчезнет из дневника и статистики.', 'Удалить');
    if (!ok || !context.mounted) return;
    final error = await context.read<DiaryModel>().remove(id);
    if (!context.mounted) return;
    error == null ? context.pop() : showMessage(context, error);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<DiaryModel>().byId(id);
    if (session == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Запись не найдена')));
    }
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Heading(formatRuDate(session.day)),
        actions: [
          IconButton(
            tooltip: 'Удалить',
            icon: const Icon(LucideIcons.trash2),
            onPressed: () => _delete(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            child: Column(
              children: [
                LabelValueRow(label: 'Длительность', value: '${session.durationMin} мин'),
                if (session.volume > 0)
                  LabelValueRow(label: 'Поднято', value: '${session.volume.round()} кг'),
                if (session.rpe != null)
                  LabelValueRow(label: 'Тяжесть', value: '${session.rpe} из 10'),
                LabelValueRow(
                    label: 'Тип',
                    value: session.source == 'daily' ? 'По плану дня' : 'Своя тренировка'),
                if (session.isPending)
                  const LabelValueRow(label: 'Статус', value: 'Ждёт отправки на сервер'),
                if (session.notes.isNotEmpty)
                  LabelValueRow(label: 'Заметка', value: session.notes),
              ],
            ),
          ),
          for (final e in session.entries) ...[
            const SizedBox(height: 24),
            SectionCard(
              title: e.name,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, s) in e.sets.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text('${i + 1}.  ${s.label}'),
                    ),
                  if (e.bestOneRepMax > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('Расчётный максимум: ${e.bestOneRepMax.round()} кг',
                          style: TextStyle(color: scheme.primary)),
                    ),
                ],
              ),
            ),
          ],
          if (session.entries.isEmpty)
            for (final name in session.exercises)
              ListTile(leading: const Icon(LucideIcons.dumbbell), title: Text(name)),
        ],
      ),
    );
  }
}
