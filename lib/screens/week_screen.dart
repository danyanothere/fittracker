import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../domain/coach.dart';
import '../domain/daily_planner.dart';
import '../models/profile_model.dart';
import '../models/today_model.dart';
import '../models/training_profile.dart';
import '../theme.dart';
import '../utils/ru_date.dart';
import '../widgets/app_icon.dart';
import '../widgets/ui.dart';
import '../widgets/week_goal.dart';
import 'sport_calendar_screen.dart';

// План на 7 дней списком. Матч добавляется прямо здесь: видно, как неделя меняется.
class WeekScreen extends StatelessWidget {
  const WeekScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final today = context.watch<TodayModel>();
    final week = today.week;
    return Scaffold(
      appBar: AppBar(title: const Heading('План на 7 дней')),
      body: week.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                Text('${formatRuShort(week.first.day)}, дальше ещё 6 дней. '
                    'План меняется после каждой тренировки.',
                    style: TextStyle(color: context.c.muted)),
                const SizedBox(height: 24),
                const WeekGoal(),
                const SizedBox(height: 28),
                for (final (i, p) in week.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _DayRow(plan: p, isToday: i == 0, done: i == 0 && today.doneToday != null),
                  ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => addSportEvent(context),
                  icon: const Icon(LucideIcons.plus),
                  label: Text('Добавить ${(context.watch<ProfileModel>().profile?.sport ?? Sport.none).event}'),
                ),
              ],
            ),
    );
  }
}

class _DayRow extends StatelessWidget {
  final DailyPlan plan;
  final bool isToday;
  final bool done;
  const _DayRow({required this.plan, required this.isToday, required this.done});

  void _open(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${ruWeekdays[plan.day.weekday - 1]}, ${formatRuShort(plan.day)}',
                    style: TextStyle(color: ctx.c.muted)),
                const SizedBox(height: 4),
                Heading(_title, style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 20),
                for (final item in plan.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.exercise.name, style: Theme.of(ctx).textTheme.titleMedium),
                        Text(item.summary, style: TextStyle(color: ctx.c.muted)),
                      ],
                    ),
                  ),
                if (plan.reasons.isNotEmpty) ...[
                  const Divider(height: 32),
                  Text(plan.reasons.first.text),
                ],
              ],
            ),
          ),
        ),
      );

  String get _title => switch (plan.type) {
        PlanType.strength => plan.focus.isEmpty ? 'Лёгкая' : Coach.list(plan.focus),
        PlanType.recovery => 'Отдых',
        PlanType.match => plan.title,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final text = Theme.of(context).textTheme;
    final quiet = plan.type == PlanType.recovery && !isToday;
    // почему день такой: показываем, только когда план подстроился под спорт
    final note = plan.type == PlanType.match
        ? null
        : plan.reasons.where((r) => r.kind == ReasonKind.sport).firstOrNull?.text;
    return Pressable(
      onTap: () => _open(context),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: quiet ? 8 : 16),
        decoration: BoxDecoration(
          color: quiet ? Colors.transparent : c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isToday ? c.accent : Colors.transparent, width: 1.5),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 36,
              child: Column(
                children: [
                  Text(ruWeekdaysShort[plan.day.weekday - 1],
                      style: text.labelMedium?.copyWith(color: c.muted)),
                  Text('${plan.day.day}',
                      style: text.titleLarge?.copyWith(color: quiet ? c.muted : c.text)),
                ],
              ),
            ),
            const SizedBox(width: 16),
            AppIcon(done ? AppIcons.ready : AppIcon.ofPlan(plan.type),
                size: quiet ? 20 : 26, color: c.day(plan.type)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (quiet)
                    Text(_title, style: TextStyle(color: c.muted))
                  else ...[
                    Heading(done ? 'Готово' : _title, style: text.titleLarge),
                    const SizedBox(height: 2),
                    Text(isToday ? 'Сегодня, ${plan.minutes} мин' : '${plan.minutes} мин',
                        style: TextStyle(color: c.muted)),
                  ],
                  if (note != null) ...[
                    const SizedBox(height: 4),
                    Text(note, style: text.bodySmall?.copyWith(color: c.match)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
