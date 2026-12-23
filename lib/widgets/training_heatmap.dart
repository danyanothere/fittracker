import 'package:flutter/material.dart';
import '../theme.dart';
import '../utils/ru_date.dart';

// Карта активности: последние пять недель, строка на неделю.
// День с тренировкой нажимается.
class TrainingHeatmap extends StatelessWidget {
  final Map<DateTime, int> days; // день -> число тренировок
  final ValueChanged<DateTime> onTap;
  final int weeks;
  final DateTime? now;

  const TrainingHeatmap(
      {super.key, required this.days, required this.onTap, this.weeks = 5, this.now});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final text = Theme.of(context).textTheme;
    final today = dayOf(now ?? DateTime.now());
    final start = addDays(mondayOf(today), -7 * (weeks - 1));
    return Column(
      children: [
        Row(
          children: [
            for (final d in ruWeekdaysShort)
              Expanded(
                child: Text(d,
                    textAlign: TextAlign.center,
                    style: text.labelMedium?.copyWith(color: c.muted)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (var w = 0; w < weeks; w++)
          Row(
            children: [
              for (var d = 0; d < 7; d++) Expanded(child: _cell(context, addDays(start, w * 7 + d), today)),
            ],
          ),
      ],
    );
  }

  Widget _cell(BuildContext context, DateTime day, DateTime today) {
    final c = context.c;
    final trained = (days[day] ?? 0) > 0;
    final future = day.isAfter(today);
    return Semantics(
      button: trained,
      label: '${formatRuShort(day)}${trained ? ', была тренировка' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: trained ? () => onTap(day) : null,
        child: Container(
          height: 40,
          margin: const EdgeInsets.all(3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: trained ? Palette.neon : (future ? Colors.transparent : c.high),
            borderRadius: BorderRadius.circular(12),
            border: day == today ? Border.all(color: c.accent, width: 1.5) : null,
          ),
          child: Text('${day.day}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: trained ? Palette.onNeon : (future ? c.line : c.muted))),
        ),
      ),
    );
  }
}
