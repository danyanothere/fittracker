import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/coach.dart';
import '../models/exercise.dart';
import '../models/profile_model.dart';
import '../models/today_model.dart';
import '../theme.dart';
import '../utils/ru_date.dart';
import '../widgets/app_icon.dart';
import '../widgets/body_figure.dart';
import '../widgets/mascot.dart';
import 'learning_screen.dart';

// Готовность мышц: совет, манекен и сроки. Сначала те, кому ещё нужен отдых.
class ReadinessScreen extends StatelessWidget {
  const ReadinessScreen({super.key});

  void _details(BuildContext context, TodayModel today, String muscle) {
    final ready = today.readiness[muscle] ?? 1;
    final (done, target) = today.weeklyVolume()[muscle] ?? (0.0, 0.0);
    final term = Coach.readyIn(muscle, today.daysUntilReady(muscle));
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Heading(muscle, style: Theme.of(ctx).textTheme.headlineSmall),
                    Text('${(ready * 100).round()}%',
                        style: Theme.of(ctx)
                            .textTheme
                            .displayMedium
                            ?.copyWith(color: ctx.c.readiness(ready))),
                    const SizedBox(height: 8),
                    Text(term[0].toUpperCase() + term.substring(1),
                        style: Theme.of(ctx).textTheme.titleMedium),
                    Text('За неделю ${done.round()} из ${target.round()} подходов',
                        style: TextStyle(color: ctx.c.muted)),
                  ],
                ),
              ),
              SizedBox(
                height: 200,
                child: BodyFigure(view: BodyFigure.viewFor(muscle), readiness: {muscle: ready}),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = context.watch<TodayModel>();
    final check = context.watch<ProfileModel>().checkIn;
    final sore = check != null && daysBetween(check.day, today.today) == 0
        ? check.sore
        : const <String>{};
    final readiness = today.readiness;
    final waiting = Coach.tired(readiness);
    final ready = [
      for (final m in trackedMuscles)
        if (!waiting.contains(m)) m,
    ];
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Heading('Готовность мышц')),
      body: readiness.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: [
                MaxSays(Coach.recovery(readiness, sore, today.daysUntilReady)),
                const SizedBox(height: 32),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: BodyFigure(
                      readiness: readiness,
                      onSelect: (m) => _details(context, today, m),
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                const LearningTile(),
                const SizedBox(height: 16),
                for (final m in waiting)
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _details(context, today, m),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          AppIcon(AppIcon.ofState(MuscleState.of(readiness[m]!)),
                              color: context.c.readiness(readiness[m]!)),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m, style: text.titleMedium),
                                Text(Coach.readyIn(m, today.daysUntilReady(m)),
                                    style: TextStyle(color: context.c.muted)),
                              ],
                            ),
                          ),
                          Text('${(readiness[m]! * 100).round()}%',
                              style: text.headlineSmall
                                  ?.copyWith(color: context.c.readiness(readiness[m]!))),
                        ],
                      ),
                    ),
                  ),
                if (ready.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        AppIcon(AppIcons.ready, color: context.c.accent),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text('Готовы: ${Coach.list(ready)}', style: text.titleMedium),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}
