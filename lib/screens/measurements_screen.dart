import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../data/profile_repository.dart';
import '../data/result.dart';
import '../models/measurement.dart';
import '../models/profile_model.dart';
import '../models/training_profile.dart';
import '../theme.dart';
import '../utils/ru_date.dart';
import '../widgets/error_view.dart';
import '../widgets/progress_chart.dart';
import '../widgets/section_card.dart';

class MeasurementsScreen extends StatefulWidget {
  const MeasurementsScreen({super.key});

  @override
  State<MeasurementsScreen> createState() => _MeasurementsScreenState();
}

class _MeasurementsScreenState extends State<MeasurementsScreen> {
  List<Measurement>? _items; // новые сверху
  String? _error;
  BodyMetric _metric = BodyMetric.weight;

  ProfileRepository get _repo => context.read<ProfileRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    final result = await _repo.fetchMeasurements();
    if (!mounted) return;
    setState(() {
      switch (result) {
        case Ok(:final value):
          _items = value;
        case Err(:final msg):
          _error = msg;
      }
    });
  }

  Future<void> _edit([Measurement? old]) async {
    final today = dayOf(DateTime.now());
    final current =
        old ?? _items!.where((m) => daysBetween(m.day, today) == 0).firstOrNull;
    final draft = await showModalBottomSheet<Measurement>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _MeasurementForm(current ?? Measurement(today, const {})),
    );
    if (draft == null || !mounted) return;
    final profile = context.read<ProfileModel>();
    final result = await _repo.saveMeasurement(draft);
    if (!mounted) return;
    if (result case Err(:final msg)) {
      showMessage(context, msg);
      return;
    }
    await _load();
    // свежий вес нужен и подбору стартовых весов
    final weight = metricPoints(_items ?? const [], BodyMetric.weight).lastOrNull?.$2;
    final p = profile.profile;
    if (p != null && weight != null && weight != p.weightKg) {
      await profile.saveProfile(TrainingProfile.fromJson({...p.toJson(), 'weightKg': weight}));
    }
  }

  Future<void> _delete(Measurement m) async {
    if (!await confirm(context, 'Удалить замер?', 'Замер за ${formatRuDate(m.day)} пропадёт.',
            'Удалить') ||
        !mounted) {
      return;
    }
    if (await _repo.deleteMeasurement(m.day) case Err(:final msg)) {
      if (mounted) showMessage(context, msg);
      return;
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: const Heading('Замеры тела')),
      body: items == null
          ? _error == null
              ? const Center(child: CircularProgressIndicator())
              : ErrorView(message: _error!, onRetry: _load)
          : _body(context, items),
      bottomNavigationBar: items == null
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: FilledButton(onPressed: _edit, child: const Text('Записать замер')),
            ),
    );
  }

  Widget _body(BuildContext context, List<Measurement> items) {
    final text = Theme.of(context).textTheme;
    final muted = TextStyle(color: context.c.muted);
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Text('Запиши первый замер. После второго появится график.',
              textAlign: TextAlign.center, style: muted),
        ),
      );
    }
    final points = metricPoints(items, _metric);
    final change = points.length < 2 ? null : points.last.$2 - points.first.$2;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in BodyMetric.values)
              ChoiceChip(
                label: Text(m.label),
                selected: m == _metric,
                onSelected: (_) => setState(() => _metric = m),
              ),
          ],
        ),
        const SizedBox(height: 20),
        SectionCard(
          child: points.isEmpty
              ? Text('${_metric.label}: замеров пока нет', style: muted)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${formatWeight(points.last.$2)} ${_metric.unit}',
                        style: text.headlineMedium),
                    Text(
                      change == null
                          ? 'Нужен второй замер, чтобы увидеть динамику'
                          : '${change > 0 ? '+' : ''}${formatWeight(double.parse(change.toStringAsFixed(1)))} '
                              '${_metric.unit} с ${formatRuShort(points.first.$1)}',
                      style: muted,
                    ),
                    if (points.length > 1) ...[
                      const SizedBox(height: 16),
                      ProgressChart(points: points, unit: _metric.unit, markLast: true),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 24),
        Card(
          child: Column(
            children: [
              for (final m in items)
                ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(20, 6, 8, 6),
                  title: Text(formatRuDate(m.day)),
                  subtitle: Text([
                    for (final e in m.values.entries)
                      '${e.key.label.toLowerCase()} ${formatWeight(e.value)}',
                  ].join(', ')),
                  onTap: () => _edit(m),
                  trailing: IconButton(
                    tooltip: 'Удалить замер',
                    icon: const Icon(LucideIcons.trash2, size: 20),
                    onPressed: () => _delete(m),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MeasurementForm extends StatefulWidget {
  final Measurement old;
  const _MeasurementForm(this.old);

  @override
  State<_MeasurementForm> createState() => _MeasurementFormState();
}

class _MeasurementFormState extends State<_MeasurementForm> {
  final _formKey = GlobalKey<FormState>();
  late final _fields = {
    for (final m in BodyMetric.values)
      m: TextEditingController(
          text: widget.old.values[m] == null ? '' : formatWeight(widget.old.values[m]!)),
  };

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  static double? _parse(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final values = {
      for (final e in _fields.entries)
        e.key: ?_parse(e.value.text),
    };
    if (values.isEmpty) {
      Navigator.pop(context);
    } else {
      Navigator.pop(context, Measurement(widget.old.day, values));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Heading(formatRuDate(widget.old.day), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('Можно заполнить не всё', style: TextStyle(color: context.c.muted)),
            const SizedBox(height: 20),
            for (final m in BodyMetric.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextFormField(
                  key: ValueKey(m),
                  controller: _fields[m],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))],
                  decoration: InputDecoration(labelText: m.label, suffixText: m.unit),
                  validator: (s) {
                    if ((s ?? '').trim().isEmpty) return null;
                    final v = _parse(s!);
                    return v == null || v < m.min || v > m.max
                        ? 'От ${m.min.toInt()} до ${m.max.toInt()} ${m.unit}'
                        : null;
                  },
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _save, child: const Text('Сохранить')),
          ],
        ),
      ),
    );
  }
}
