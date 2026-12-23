import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/workout_session.dart';
import '../utils/ru_date.dart';

// Карточка тренировочной сессии для дневника.
class SessionCard extends StatelessWidget {
  final WorkoutSession session;
  final VoidCallback? onTap;

  const SessionCard({super.key, required this.session, this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (session.isPending) ...[
                    Icon(LucideIcons.cloudUpload, size: 18, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      formatRuDate(session.day),
                      style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text('${session.durationMin} мин',
                      style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
              const SizedBox(height: 12),
              // одной строкой: список целиком есть внутри записи
              Text(session.exercises.join(', '),
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: text.bodyLarge),
              if (session.setCount > 0) ...[
                const SizedBox(height: 12),
                Text(
                  '${plural(session.setCount, 'подход', 'подхода', 'подходов')}'
                  '${session.volume > 0 ? ', ${session.volume.round()} кг за тренировку' : ''}',
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
              if (session.notes.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  session.notes,
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
