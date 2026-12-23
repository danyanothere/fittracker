import 'package:flutter/material.dart';
import '../theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../data/result.dart';
import '../models/catalog_model.dart';
import '../models/diary_model.dart';
import '../models/exercise.dart';
import '../models/workout_session.dart';
import '../utils/ru_date.dart';
import '../widgets/exercise_card.dart';
import '../widgets/number_field.dart';
import '../widgets/section_card.dart';

// Своя тренировка задним числом: несколько упражнений, в каждом свои подходы.
class NewSessionScreen extends StatefulWidget {
  const NewSessionScreen({super.key});

  @override
  State<NewSessionScreen> createState() => _NewSessionScreenState();
}

class _Draft {
  _Draft(this.exercise);
  final Exercise exercise;
  late final List<SetEntry> sets = [_blank];
  final List<Key> keys = [UniqueKey()];

  SetEntry get _blank => exercise.measure == Measure.time
      ? const SetEntry(seconds: 30)
      : SetEntry(reps: 10, weight: exercise.measure == Measure.weight ? 20 : 0);

  void add() {
    sets.add(sets.last);
    keys.add(UniqueKey());
  }

  void removeAt(int i) {
    sets.removeAt(i);
    keys.removeAt(i);
  }
}

class _NewSessionScreenState extends State<NewSessionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _duration = TextEditingController();
  final _notes = TextEditingController();
  final _items = <_Draft>[];
  DateTime _day = dayOf(DateTime.now());
  bool _busy = false;

  @override
  void dispose() {
    _duration.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 2),
      lastDate: now, // тренировка из будущего сломала бы расчёт восстановления
    );
    if (picked != null) setState(() => _day = picked);
  }

  Future<void> _addExercise() async {
    final taken = {for (final i in _items) i.exercise.id};
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ExercisePicker(
        options: context
            .read<CatalogModel>()
            .library
            .where((e) => !taken.contains(e.id))
            .toList(),
      ),
    );
    if (picked != null) setState(() => _items.add(_Draft(picked)));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty) {
      showMessage(context, 'Добавь хотя бы одно упражнение');
      return;
    }
    if (_items.any((i) => i.sets.any((s) => s.reps == 0 && s.seconds == 0))) {
      showMessage(context, 'В каждом подходе нужны повторы или время');
      return;
    }
    setState(() => _busy = true);
    final result = await context.read<DiaryModel>().add(WorkoutSession(
          id: 0, // временный id: настоящую идентичность даст сервер
          day: _day,
          durationMin: int.parse(_duration.text),
          notes: _notes.text.trim(),
          entries: [
            for (final i in _items)
              ExerciseEntry(
                exerciseId: i.exercise.id,
                name: i.exercise.name,
                muscleGroup: i.exercise.muscleGroup,
                sets: List.of(i.sets),
              ),
          ],
        ));
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Ok():
        context.pop();
      case Err(:final msg):
        showMessage(context, msg);
    }
  }

  Widget _setRow(_Draft item, int i) {
    final s = item.sets[i];
    void update({double? weight, int? reps, int? seconds}) => setState(() => item.sets[i] = SetEntry(
          weight: weight ?? item.sets[i].weight,
          reps: reps ?? item.sets[i].reps,
          seconds: seconds ?? item.sets[i].seconds,
        ));
    return Padding(
      key: item.keys[i],
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 24, child: Text('${i + 1}')),
          if (item.exercise.measure == Measure.weight) ...[
            Expanded(
              child: NumberField(
                  value: s.weight, suffix: 'кг', decimal: true, onChanged: (v) => update(weight: v)),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: item.exercise.measure == Measure.time
                ? NumberField(
                    value: s.seconds.toDouble(),
                    suffix: 'с',
                    onChanged: (v) => update(seconds: v.toInt()))
                : NumberField(
                    value: s.reps.toDouble(),
                    suffix: 'повт',
                    onChanged: (v) => update(reps: v.toInt())),
          ),
          IconButton(
            tooltip: 'Убрать подход',
            icon: const Icon(LucideIcons.x, size: 20),
            onPressed: item.sets.length == 1 ? null : () => setState(() => item.removeAt(i)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Heading('Своя тренировка')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(LucideIcons.calendarDays),
                title: Text(formatRuDate(_day)),
                trailing: const Icon(LucideIcons.chevronDown),
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _duration,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              decoration: const InputDecoration(
                labelText: 'Длительность, мин',
                prefixIcon: Icon(LucideIcons.timer),
              ),
              validator: (value) {
                final minutes = int.tryParse(value ?? '');
                if (minutes == null) return 'Введите число';
                if (minutes <= 0) return 'Длительность должна быть больше нуля';
                return null;
              },
            ),
            const SizedBox(height: 12),
            for (final item in _items) ...[
              SectionCard(
                key: ObjectKey(item),
                title: item.exercise.name,
                trailing: IconButton(
                  tooltip: 'Убрать упражнение',
                  icon: const Icon(LucideIcons.trash2),
                  onPressed: () => setState(() => _items.remove(item)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < item.sets.length; i++) _setRow(item, i),
                    TextButton.icon(
                      onPressed: () => setState(item.add),
                      icon: const Icon(LucideIcons.plus, size: 18),
                      label: const Text('Подход'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: _addExercise,
              icon: const Icon(LucideIcons.plus),
              label: const Text('Добавить упражнение'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Заметки', alignLabelWithHint: true),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _save, child: const Text('Сохранить')),
          ],
        ),
      ),
    );
  }
}

class _ExercisePicker extends StatefulWidget {
  final List<Exercise> options;
  const _ExercisePicker({required this.options});

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final found = widget.options
        .where((e) =>
            e.name.toLowerCase().contains(q) || e.muscleGroup.toLowerCase().contains(q))
        .toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Название или группа мышц',
              prefixIcon: Icon(LucideIcons.search),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: found.isEmpty
                ? const Center(child: Text('Ничего не найдено'))
                : ListView.builder(
                    itemCount: found.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: ExerciseCard(
                        exercise: found[i],
                        onTap: () => Navigator.pop(context, found[i]),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
