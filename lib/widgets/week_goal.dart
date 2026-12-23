import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/diary_model.dart';
import '../models/profile_model.dart';
import '../models/today_model.dart';
import '../theme.dart';

// Цель недели: «3 из 4» и столько же делений.
class WeekGoal extends StatelessWidget {
  const WeekGoal({super.key});

  @override
  Widget build(BuildContext context) {
    final day = context.watch<TodayModel>().today;
    final done = context.watch<DiaryModel>().thisWeekCount(now: day);
    final goal = context.watch<ProfileModel>().profile?.daysPerWeek ?? 3;
    return Semantics(
      label: 'Силовых на этой неделе: $done из $goal',
      excludeSemantics: true,
      child: Row(
        children: [
          Text('$done из $goal', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(width: 16),
          for (var i = 0; i < goal; i++)
            Expanded(
              child: Container(
                height: 8,
                margin: EdgeInsets.only(left: i == 0 ? 0 : 6),
                decoration: BoxDecoration(
                  color: i < done ? context.c.accent : context.c.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
