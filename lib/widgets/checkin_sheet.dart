import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../data/sleep_source.dart';
import '../domain/coach.dart';
import '../models/training_profile.dart';
import '../theme.dart';
import 'body_figure.dart';
import 'ui.dart';

// Короткий опрос перед планом. Боль отмечается прямо на фигуре.
Future<CheckIn?> showCheckInSheet(BuildContext context, DateTime day, CheckIn? current) =>
    showModalBottomSheet<CheckIn>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _CheckInForm(day: day, current: current),
    );

class _CheckInForm extends StatefulWidget {
  final DateTime day;
  final CheckIn? current; // ответ за этот день, если он уже есть
  const _CheckInForm({required this.day, required this.current});

  @override
  State<_CheckInForm> createState() => _CheckInFormState();
}

class _CheckInFormState extends State<_CheckInForm> {
  late final _start = widget.current ?? CheckIn(day: widget.day);
  late int _sleep = _start.sleep;
  late int _energy = _start.energy;
  late int _minutes = _start.minutes;
  Duration? _measured; // сон по данным часов
  bool _back = false;
  static const _times = [20, 30, 45, 60, 90];
  late final Set<String> _sore = {..._start.sore};
  bool _sleepTouched = false;

  @override
  void initState() {
    super.initState();
    _readSleep();
  }

  Future<void> _readSleep() async {
    final slept = await context.read<SleepSource?>()?.lastNight(widget.day);
    if (slept == null || !mounted) return;
    setState(() {
      _measured = slept;
      // свой ответ человека важнее часов
      if (widget.current == null && !_sleepTouched) _sleep = sleepScore(slept);
    });
  }

  void _toggleSore(String m) {
    HapticFeedback.selectionClick();
    setState(() => _sore.contains(m) ? _sore.remove(m) : _sore.add(m));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Heading('Как ты сегодня?', style: text.headlineMedium),
                const SizedBox(height: 4),
                Text('Отметь состояние, и я подстрою тренировку',
                    style: TextStyle(color: context.c.muted)),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _MoodRow(
                          title: 'Сон',
                          labels: const ['Почти не спал', 'Плохо', 'Нормально', 'Хорошо', 'Отлично'],
                          value: _sleep,
                          onChanged: (v) => setState(() {
                            _sleep = v;
                            _sleepTouched = true;
                          }),
                        ),
                        if (_measured case final d?) ...[
                          const SizedBox(height: 10),
                          Text('По данным часов: ${d.inHours} ч ${d.inMinutes % 60} мин',
                              style: TextStyle(color: context.c.muted)),
                        ],
                        const SizedBox(height: 24),
                        _MoodRow(
                          title: 'Энергия',
                          labels: const ['Нет сил', 'Мало', 'Средне', 'Бодро', 'На максимум'],
                          value: _energy,
                          onChanged: (v) => setState(() => _energy = v),
                        ),
                        const SizedBox(height: 24),
                        Text('Время, минут', style: text.titleMedium),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            for (final (i, m) in _times.indexed) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(
                                child: _TimeChip(
                                  minutes: m,
                                  selected: m == _minutes,
                                  onTap: () => setState(() => _minutes = m),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(child: Heading('Что болит?', style: text.titleLarge)),
                    TextButton.icon(
                      onPressed: () => setState(() => _back = !_back),
                      icon: const Icon(LucideIcons.refreshCw, size: 18),
                      label: Text(_back ? 'Показать спереди' : 'Показать сзади'),
                    ),
                  ],
                ),
                Text(
                  _sore.isEmpty
                      ? 'Нажми на мышцу или пропусти, если всё хорошо'
                      : 'Болит: ${Coach.list(_sore.toList())}',
                  style: TextStyle(color: _sore.isEmpty ? context.c.muted : context.c.tired),
                ),
                const SizedBox(height: 16),
                Center(
                  child: SizedBox(
                    height: 360,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: BodyFigure(
                        key: ValueKey(_back),
                        view: _back ? BodyView.back : BodyView.front,
                        colors: {for (final m in _sore) m: context.c.tired},
                        onSelect: _toggleSore,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: FilledButton(
              onPressed: () => Navigator.pop(
                context,
                CheckIn(
                    day: widget.day, sleep: _sleep, energy: _energy, sore: _sore, minutes: _minutes),
              ),
              child: const Text('Обновить план'),
            ),
          ),
        ),
      ],
    );
  }
}

class _TimeChip extends StatelessWidget {
  final int minutes;
  final bool selected;
  final VoidCallback onTap;
  const _TimeChip({required this.minutes, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        label: '$minutes минут',
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? Palette.neon : context.c.high,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text('$minutes',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(color: selected ? Palette.onNeon : context.c.text)),
          ),
        ),
      );
}

class _MoodRow extends StatelessWidget {
  final String title;
  final List<String> labels;
  final int value;
  final ValueChanged<int> onChanged;
  const _MoodRow(
      {required this.title, required this.labels, required this.value, required this.onChanged});

  static const _icons = [
    LucideIcons.angry,
    LucideIcons.frown,
    LucideIcons.meh,
    LucideIcons.smile,
    LucideIcons.laugh,
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            Text(labels[value - 1], style: TextStyle(color: context.c.muted)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 1; i <= 5; i++)
              Semantics(
                label: '$title: ${labels[i - 1]}',
                selected: i == value,
                child: Pressable(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onChanged(i);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == value ? Palette.neon : context.c.high,
                    ),
                    child: Icon(_icons[i - 1],
                        size: 26, color: i == value ? Palette.onNeon : context.c.muted),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
