import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../app_loader.dart';
import '../domain/coach.dart';
import '../domain/daily_planner.dart';
import '../models/diary_model.dart';
import '../models/exercise.dart';
import '../models/profile_model.dart';
import '../models/today_model.dart';
import '../models/workout_model.dart';
import '../theme.dart';
import '../utils/ru_date.dart';
import '../widgets/checkin_sheet.dart';
import '../widgets/error_view.dart';
import '../widgets/app_icon.dart';
import '../widgets/body_figure.dart';
import '../widgets/mascot.dart';
import '../widgets/section_card.dart';
import '../widgets/ui.dart';
import '../widgets/week_goal.dart';
import 'edit_profile_screen.dart';

// Главный экран: готовая тренировка на сегодня и объяснение, почему она такая.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileModel>();
    if (profile.needsOnboarding) return const EditProfileScreen(onboarding: true);

    final today = context.watch<TodayModel>();
    final diary = context.watch<DiaryModel>();
    final plan = today.plan;
    // ещё ни одной тренировки по плану; пара записей вручную не считается
    final newcomer = profile.profile != null &&
        diary.sessions.length < 3 &&
        diary.sessions.every((s) => s.source != 'daily');
    final last = profile.checkIn;
    final answered = last != null && daysBetween(last.day, today.today) == 0;
    // самочувствие меняет план, поэтому вопрос стоит перед тренировкой
    final askFirst = !answered && today.doneToday == null;

    final Widget body;
    if (plan != null) {
      body = RefreshIndicator(
        onRefresh: () => context.read<AppLoader>().enter(),
        // Column, а не ListView: блоки не строятся заново при прокрутке
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (diary.isOffline) ...[const _OfflineNote(), const SizedBox(height: 20)],
            // начатый план дня продолжают из главной карточки, а отдельная нужна,
            // если план с тех пор сменился
            if (today.doneToday != null || context.watch<WorkoutModel>().title != plan.title)
              const _ActiveWorkoutCard(),
            // в день отдыха, матча и после тренировки Макс уже есть в карточке
            if (newcomer && today.doneToday == null) ...[
              Appear(
                child: MaxSays(Coach.welcome(
                    profile.account!.name, profile.profile!, plan,
                    answered: answered)),
              ),
              const SizedBox(height: 24),
            ] else if (today.doneToday == null && plan.type == PlanType.strength) ...[
              Appear(child: MaxSays(Coach.today(plan, today.readiness))),
              const SizedBox(height: 24),
            ],
            if (askFirst) ...[
              Appear(child: _CheckInCard(today: today, profile: profile)),
              const SizedBox(height: 20),
            ],
            Appear(
              child: today.doneToday != null ? _DoneHero(today: today) : _PlanHero(plan: plan),
            ),
            if (!askFirst) ...[
              const SizedBox(height: 20),
              Appear(order: 1, child: _CheckInCard(today: today, profile: profile)),
            ],
            const SizedBox(height: 40),
            if (today.doneToday == null) ...[
              Appear(order: 2, child: _ExercisesCard(plan: plan)),
              const SizedBox(height: 40),
            ],
            Appear(order: 3, child: _ReadinessTile(today: today)),
            const SizedBox(height: 20),
            Appear(order: 4, child: _WeekTile(today: today)),
          ]),
        ),
      );
    } else {
      final error = profile.error ?? diary.error;
      body = error != null
          ? ErrorView(message: error, onRetry: () => context.read<AppLoader>().enter())
          : const Center(child: CircularProgressIndicator());
    }

    final now = today.today;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Heading('Сегодня'),
            Text('${ruWeekdays[now.weekday - 1]}, ${formatRuShort(now)}',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
      body: body,
    );
  }
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pending = context.watch<DiaryModel>().pendingCount;
    return Row(
      children: [
        Icon(LucideIcons.cloudOff, size: 18, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            pending == 0
                ? 'Нет связи, показаны сохранённые данные'
                : 'Нет связи. Отправим позже: ${plural(pending, 'тренировка', 'тренировки', 'тренировок')}',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

// незаконченная тренировка: можно вернуться после закрытия приложения
class _ActiveWorkoutCard extends StatelessWidget {
  const _ActiveWorkoutCard();

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WorkoutModel>();
    if (!w.isActive) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Pressable(
        onTap: () => context.push('/workout'),
        child: Card(
          color: context.c.high,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(LucideIcons.circlePlay, color: context.c.accent, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Тренировка идёт',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      Text('Сделано ${w.doneSets} из ${w.totalSets} подходов',
                          style: TextStyle(color: context.c.muted)),
                    ],
                  ),
                ),
                const Icon(LucideIcons.arrowRight),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CheckInCard extends StatelessWidget {
  final TodayModel today;
  final ProfileModel profile;
  const _CheckInCard({required this.today, required this.profile});

  @override
  Widget build(BuildContext context) {
    final saved = profile.checkIn;
    final check = saved != null && daysBetween(saved.day, today.today) == 0 ? saved : null;
    return Pressable(
      onTap: () async {
        if (check == null) await today.freezeForecast();
        if (!context.mounted) return;
        final result = await showCheckInSheet(context, today.today, check);
        if (result == null) return;
        await profile.saveCheckIn(result);
        final note = Coach.feedback([
          for (final c in today.accuracy(tellingOnly: false).checks)
            if (daysBetween(c.day, today.today) == 0) c,
        ]);
        if (note != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(note)));
        }
      },
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              AppIcon(check == null ? AppIcons.energy : AppIcons.ready,
                  size: 28, color: check == null ? context.c.accent : null),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(check == null ? 'Как самочувствие?' : 'Самочувствие учтено',
                        style: Theme.of(context).textTheme.titleMedium),
                    Text(
                      check == null
                          ? 'Подстрою план под сон и боль'
                          : 'Сон ${check.sleep}/5, энергия ${check.energy}/5, ${check.minutes} мин'
                              '${check.sore.isEmpty ? '' : ', болит: ${check.sore.join(', ').toLowerCase()}'}',
                      style: TextStyle(color: context.c.muted),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronRight, color: context.c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

// Главная карточка дня. Цвет зависит от типа дня, на фигуре горят мышцы дня.
class _PlanHero extends StatelessWidget {
  final DailyPlan plan;
  const _PlanHero({required this.plan});

  Future<void> _start(BuildContext context) async {
    final workout = context.read<WorkoutModel>();
    if (workout.isActive) {
      final ok = await confirm(context, 'Начать заново?',
          'Уже идёт другая тренировка. Её отметки пропадут.', 'Начать');
      if (!ok) return;
    }
    workout.start(plan);
    if (context.mounted) context.push('/workout');
  }

  @override
  Widget build(BuildContext context) {
    final color = context.c.day(plan.type);
    final model = context.read<TodayModel>();
    final live = context.watch<WorkoutModel>();
    final going = live.isActive && live.title == plan.title;
    final text = Theme.of(context).textTheme;
    return _HeroFrame(
      figure: switch (plan.type) {
        PlanType.strength => BodyFigure(
            view: plan.focus.isEmpty ? BodyView.front : BodyFigure.viewFor(plan.focus.first),
            colors: {for (final m in plan.focus) m: color},
          ),
        PlanType.recovery => const SizedBox(width: 164, child: Mascot(MascotPose.rest)),
        PlanType.match => const SizedBox(width: 164, child: Mascot(MascotPose.match)),
      },
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (plan.type != PlanType.strength) ...[
            Text(Coach.today(plan, model.readiness)),
            const SizedBox(height: 20),
          ],
          FilledButton(
            onPressed: () => going ? context.push('/workout') : _start(context),
            child: Text(going
                ? 'Продолжить, ${live.doneSets} из ${live.totalSets}'
                : plan.type == PlanType.strength
                    ? 'Начать тренировку'
                    : 'Начать'),
          ),
          // в обычный день кнопка одна, «Другой вариант» живёт у списка упражнений
          if (going || model.isForced || plan.type != PlanType.strength) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: context.c.muted),
                onPressed: going
                    ? () => _start(context)
                    : () => model.trainAnyway(!model.isForced),
                child: Text(going
                    ? 'Начать заново'
                    : model.isForced
                        ? 'Вернуть отдых'
                        : 'Всё равно хочу силовую'),
              ),
            ),
          ],
        ],
      ),
      children: [
        Text(
          switch (plan.type) {
            PlanType.strength => 'Тренировка дня',
            PlanType.recovery => 'Восстановление',
            PlanType.match => 'Береги силы',
          },
          style: TextStyle(color: context.c.muted),
        ),
        const SizedBox(height: 20),
        Heading(
          switch (plan.type) {
            PlanType.strength => plan.focus.isEmpty ? plan.title : plan.focus.join('\n'),
            PlanType.recovery => 'День\nотдыха',
            PlanType.match => plan.title.replaceFirst(' ', '\n'),
          },
          style: text.headlineMedium?.copyWith(height: 1.12),
        ),
        const SizedBox(height: 24),
        Text(
          '${plan.minutes} мин\n'
          '${plural(plan.items.length, 'упражнение', 'упражнения', 'упражнений')}',
          style: TextStyle(color: context.c.muted, height: 1.5),
        ),
      ],
    );
  }
}

class _HeroFrame extends StatelessWidget {
  final Widget figure;
  final List<Widget> children;
  final Widget footer;
  const _HeroFrame(
      {required this.figure, required this.children, required this.footer});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      decoration: BoxDecoration(
        color: context.c.card,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: context.c.shadow, blurRadius: 24, offset: const Offset(0, 8))],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
              ),
              SizedBox(height: 300, child: figure),
            ],
          ),
          const SizedBox(height: 24),
          footer,
        ],
      ),
    );
  }
}

class _DoneHero extends StatelessWidget {
  final TodayModel today;
  const _DoneHero({required this.today});

  @override
  Widget build(BuildContext context) {
    final session = today.doneToday!;
    final next = today.week.length > 1 ? today.week[1] : null;
    final text = Theme.of(context).textTheme;
    return _HeroFrame(
      figure: const SizedBox(width: 176, child: Mascot(MascotPose.record)),
      footer: Column(
        children: [
          const Text('Завтра утром отметь, что болит. Так я пойму, как быстро '
              'восстанавливаешься именно ты.'),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => context.push('/diary/${session.id}'),
            child: const Text('Открыть запись'),
          ),
        ],
      ),
      children: [
        Text('Сегодня', style: TextStyle(color: context.c.accent, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Heading('Готово!', style: text.headlineMedium),
        const SizedBox(height: 12),
        Text(
          [
            '${session.durationMin} мин',
            if (session.setCount > 0) plural(session.setCount, 'подход', 'подхода', 'подходов'),
            if (session.volume > 0) '${session.volume.round()} кг',
          ].join('\n'),
          style: const TextStyle(fontWeight: FontWeight.w600, height: 1.5),
        ),
        if (next != null) ...[
          const SizedBox(height: 18),
          Text('Завтра', style: TextStyle(color: context.c.muted)),
          Text(next.type == PlanType.recovery ? 'Отдых' : next.title,
              style: text.titleMedium),
        ],
      ],
    );
  }
}

// Главная причина плана одной строкой, остальные по нажатию.
class _WhyRow extends StatelessWidget {
  final List<PlanReason> reasons;
  const _WhyRow({required this.reasons});

  void _open(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Heading('Почему такой план', style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 28),
                for (final r in reasons)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppIcon(switch (r.kind) {
                          ReasonKind.recovery => AppIcons.healing,
                          ReasonKind.volume => AppIcons.strength,
                          ReasonKind.sport => AppIcons.match,
                          ReasonKind.wellbeing => AppIcons.sore,
                          ReasonKind.schedule => AppIcons.today,
                          ReasonKind.progress => AppIcons.progress,
                        }),
                        const SizedBox(width: 16),
                        Expanded(child: Text(r.text)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (reasons.isEmpty) return const SizedBox();
    return Pressable(
      onTap: () => _open(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Почему такой план', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(reasons.first.text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.c.muted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(LucideIcons.chevronRight, color: context.c.muted),
          ],
        ),
      ),
    );
  }
}

class _ExercisesCard extends StatelessWidget {
  final DailyPlan plan;
  const _ExercisesCard({required this.plan});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Heading('Упражнения', style: text.titleLarge)),
              if (plan.type == PlanType.strength && !context.watch<TodayModel>().isForced)
                TextButton(
                  onPressed: context.read<TodayModel>().anotherVariant,
                  child: const Text('Другой вариант'),
                ),
            ],
          ),
          if (plan.type == PlanType.strength)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Сначала ${DailyPlanner.warmupMin} минут разминки',
                  style: TextStyle(color: context.c.muted)),
            ),
          const SizedBox(height: 12),
          // пояснение к весу показывает экран тренировки
          for (final item in plan.items)
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.push('/catalog/${item.exercise.id}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.exercise.name, style: text.titleMedium),
                          const SizedBox(height: 4),
                          Text(item.summary, style: TextStyle(color: context.c.muted)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Заменить упражнение',
                      icon: Icon(LucideIcons.arrowLeftRight, size: 20, color: context.c.muted),
                      onPressed: () {
                        if (!context.read<TodayModel>().swap(item)) {
                          showMessage(context, 'Подходящей замены на сегодня нет');
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          const Divider(height: 32),
          _WhyRow(reasons: plan.reasons),
        ],
      ),
    );
  }
}

// Маленький манекен с готовностью; подробности на своём экране.
class _ReadinessTile extends StatelessWidget {
  final TodayModel today;
  const _ReadinessTile({required this.today});

  @override
  Widget build(BuildContext context) {
    final waiting = Coach.tired(today.readiness);
    return Pressable(
      onTap: () => context.push('/today/readiness'),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              SizedBox(
                height: 120,
                child: IgnorePointer(child: BodyFigure(readiness: today.readiness)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Heading('Готовность мышц', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      waiting.isEmpty
                          ? 'Все мышцы свежие'
                          : waiting.length == trackedMuscles.length
                              ? 'Отдыхает всё тело'
                              : 'Отдыхают: ${Coach.list(waiting)}',
                      style: TextStyle(color: context.c.muted),
                    ),
                  ],
                ),
              ),
              Icon(LucideIcons.chevronRight, color: context.c.muted),
            ],
          ),
        ),
      ),
    );
  }
}

// Неделя вперёд тонкой полоской, полный план по нажатию.
class _WeekTile extends StatelessWidget {
  final TodayModel today;
  const _WeekTile({required this.today});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Pressable(
      onTap: () => context.push('/today/week'),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Heading('План на 7 дней', style: text.titleLarge)),
                  Icon(LucideIcons.chevronRight, color: context.c.muted),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  for (final (i, p) in today.week.indexed)
                    Expanded(
                      child: Column(
                        children: [
                          Text(ruWeekdaysShort[p.day.weekday - 1],
                              style: text.labelMedium
                                  ?.copyWith(color: i == 0 ? context.c.text : context.c.muted)),
                          const SizedBox(height: 10),
                          AppIcon(
                            i == 0 && today.doneToday != null
                                ? AppIcons.ready
                                : AppIcon.ofPlan(p.type),
                            color: context.c.day(p.type),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              const WeekGoal(),
            ],
          ),
        ),
      ),
    );
  }
}
