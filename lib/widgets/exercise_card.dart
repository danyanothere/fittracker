import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/exercise.dart';
import '../theme.dart';
import 'body_figure.dart';

// Карточка упражнения. Используется в каталоге и в форме новой сессии.
class ExerciseCard extends StatelessWidget {
  final Exercise exercise;
  final VoidCallback? onTap;

  const ExerciseCard({super.key, required this.exercise, this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 68,
                padding: const EdgeInsets.symmetric(vertical: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.c.high,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: BodyFigure(
                  view: BodyFigure.viewFor(exercise.muscleGroup),
                  colors: {
                    if (exercise.muscleGroup == fullBodyGroup)
                      for (final m in trackedMuscles) m: context.c.accent
                    else
                      exercise.muscleGroup: context.c.accent,
                    if (exercise.isMobility)
                      for (final m in exercise.secondary.keys) m: context.c.blue,
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exercise.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      exercise.own ? '${exercise.muscleGroup}, своё' : exercise.muscleGroup,
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(LucideIcons.chevronRight, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
