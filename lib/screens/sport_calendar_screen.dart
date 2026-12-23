import 'package:flutter/material.dart';
import '../theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../models/profile_model.dart';
import '../models/training_profile.dart';
import '../utils/ru_date.dart';
import '../widgets/section_card.dart';

// Форма события; план пересчитается сам, как только оно сохранится.
Future<void> addSportEvent(BuildContext context) async {
  final drafts = await showModalBottomSheet<List<SportEvent>>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _EventForm(),
  );
  if (drafts == null || !context.mounted) return;
  final error = await context.read<ProfileModel>().addEvents(drafts);
  if (error != null && context.mounted) showMessage(context, error);
}

// Матчи и занятия другим спортом. План учитывает их до и после.
class SportCalendarScreen extends StatelessWidget {
  const SportCalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final model = context.watch<ProfileModel>();
    final events = model.upcoming();
    final sport = model.profile?.sport ?? Sport.none;
    return Scaffold(
      appBar: AppBar(title: const Heading('Другой спорт')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(LucideIcons.plus),
        label: const Text('Событие'),
        onPressed: () => addSportEvent(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
        children: [
          Text(sport == Sport.none
              ? 'В анкете не выбран спорт. Выбери его, чтобы план знал, какие мышцы беречь.'
              : 'Накануне ${sport.eventOf} план не нагружает: '
                  '${sport.keyMuscles.isEmpty ? 'ограничений нет' : sport.keyMuscles.join(', ').toLowerCase()}. '
                  'После него ждёт восстановления.'),
          const SizedBox(height: 16),
          if (events.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: Center(child: Text('Ближайших событий нет')),
            ),
          for (final e in events)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: Icon(e.isMatch ? LucideIcons.trophy : LucideIcons.footprints),
                  title: Text(e.label),
                  subtitle: Text('${ruWeekdays[e.day.weekday - 1]}, ${formatRuShort(e.day)}, '
                      'нагрузка ${const ['лёгкая', 'обычная', 'высокая'][e.intensity - 1]}'),
                  trailing: IconButton(
                    tooltip: 'Удалить',
                    icon: const Icon(LucideIcons.trash2),
                    onPressed: () async {
                      final error = await context.read<ProfileModel>().removeEvent(e.id);
                      if (error != null && context.mounted) showMessage(context, error);
                    },
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EventForm extends StatefulWidget {
  const _EventForm();

  @override
  State<_EventForm> createState() => _EventFormState();
}

class _EventFormState extends State<_EventForm> {
  DateTime _day = addDays(DateTime.now(), 1);
  bool _match = true;
  int _intensity = 2;
  bool _weekly = false;
  final _title = TextEditingController();
  Sport get _sport => context.read<ProfileModel>().profile?.sport ?? Sport.none;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, label: Text(_sport.eventTitle)),
              const ButtonSegment(value: false, label: Text('Тренировка')),
            ],
            selected: {_match},
            onSelectionChanged: (s) => setState(() => _match = s.first),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(LucideIcons.calendarDays),
            title: Text(formatRuDate(_day)),
            trailing: const Icon(LucideIcons.chevronDown),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: _day,
                firstDate: dayOf(now),
                lastDate: DateTime(now.year + 1, now.month, now.day),
              );
              if (picked != null) setState(() => _day = picked);
            },
          ),
          TextField(
            controller: _title,
            maxLength: 40,
            decoration: const InputDecoration(labelText: 'Название (необязательно)'),
          ),
          const Text('Нагрузка'),
          const SizedBox(height: 6),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 1, label: Text('Лёгкая')),
              ButtonSegment(value: 2, label: Text('Обычная')),
              ButtonSegment(value: 3, label: Text('Высокая')),
            ],
            selected: {_intensity},
            onSelectionChanged: (s) => setState(() => _intensity = s.first),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Повторять 4 недели'),
            value: _weekly,
            onChanged: (v) => setState(() => _weekly = v),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, [
              for (var i = 0; i < (_weekly ? 4 : 1); i++)
                SportEvent(
                  id: 0,
                  day: addDays(_day, 7 * i),
                  isMatch: _match,
                  title: _title.text.trim().isEmpty && _match
                      ? _sport.eventTitle
                      : _title.text.trim(),
                  intensity: _intensity,
                ),
            ]),
            child: const Text('Добавить'),
          ),
        ],
      ),
    );
  }
}
