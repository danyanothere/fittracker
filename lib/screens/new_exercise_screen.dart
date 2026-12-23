import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/catalog_model.dart';
import '../models/exercise.dart';
import '../theme.dart';
import '../widgets/section_card.dart';

// Своё упражнение: попадает в каталог, дневник и подбор тренировки.
class NewExerciseScreen extends StatefulWidget {
  const NewExerciseScreen({super.key});

  @override
  State<NewExerciseScreen> createState() => _NewExerciseScreenState();
}

class _NewExerciseScreenState extends State<NewExerciseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _technique = TextEditingController();
  String _group = trackedMuscles.first;
  String _equipment = 'none';
  Measure _measure = Measure.reps;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _technique.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final error = await context.read<CatalogModel>().create(Exercise(
          id: 0, // настоящий id даст сервер
          name: _name.text.trim(),
          muscleGroup: _group,
          equipment: _equipment,
          measure: _measure,
          technique: _technique.text.trim(),
        ));
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      context.pop();
    } else {
      showMessage(context, error);
    }
  }

  Widget _choice<T>(String title, Map<T, String> options, T value, ValueChanged<T> set) => Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final MapEntry(key: v, value: label) in options.entries)
                  ChoiceChip(
                    label: Text(label),
                    selected: v == value,
                    onSelected: (_) => setState(() => set(v)),
                  ),
              ],
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Heading('Своё упражнение')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            TextFormField(
              controller: _name,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Название', counterText: ''),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Как называется упражнение?' : null,
            ),
            _choice('Главная мышца', {for (final m in muscleGroups.skip(1)) m: m}, _group,
                (v) => _group = v),
            _choice('Оборудование', equipmentLabels, _equipment, (v) => _equipment = v),
            _choice(
                'Что записывать',
                const {
                  Measure.reps: 'Повторы',
                  Measure.weight: 'Вес и повторы',
                  Measure.time: 'Время',
                },
                _measure,
                (v) => _measure = v),
            const SizedBox(height: 28),
            TextFormField(
              controller: _technique,
              maxLines: 4,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'Как выполнять (можно пропустить)',
                  counterText: '',
                  alignLabelWithHint: true),
            ),
            const SizedBox(height: 28),
            FilledButton(onPressed: _busy ? null : _save, child: const Text('Сохранить')),
          ],
        ),
      ),
    );
  }
}
