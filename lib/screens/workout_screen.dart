import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../data/result.dart';
import '../domain/coach.dart';
import '../domain/daily_planner.dart';
import '../domain/recovery_model.dart';
import '../models/diary_model.dart';
import '../models/exercise.dart';
import '../models/today_model.dart';
import '../models/workout_model.dart';
import '../models/workout_session.dart';
import '../theme.dart';
import '../utils/ru_date.dart';
import '../widgets/body_figure.dart';
import '../widgets/exercise_art.dart';
import '../widgets/mascot.dart';
import '../widgets/ring.dart';
import '../widgets/stat_tile.dart';
import '../widgets/section_card.dart';
import '../widgets/ui.dart';

// Идущая тренировка: отметка подходов, правка весов, таймер отдыха.
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  late final Timer _timer;
  bool _saving = false;
  ({WorkoutSession session, List<String> records})? _result; // уже сохранена
  PageController _pages = PageController();
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final w = context.read<WorkoutModel>();
      if (w.restUntil != null && !w.restUntil!.isAfter(DateTime.now())) {
        w.stopRest();
        HapticFeedback.vibrate(); // отдых закончился
      }
      setState(() {}); // часы
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _leave() => context.canPop() ? context.pop() : context.go('/today');

  Future<void> _cancel() async {
    final ok = await confirm(
        context, 'Удалить эту тренировку?', 'Отмеченные подходы пропадут.', 'Удалить');
    if (!ok || !mounted) return;
    final workout = context.read<WorkoutModel>();
    _leave();
    await workout.finish();
  }

  Future<void> _finish() async {
    final workout = context.read<WorkoutModel>();
    if (workout.doneSets == 0) {
      showMessage(context, 'Отметь хотя бы один подход');
      return;
    }
    final result = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _FinishSheet(done: workout.doneSets, total: workout.totalSets),
    );
    if (result == null || !mounted) return;
    setState(() => _saving = true);
    final diary = context.read<DiaryModel>();
    final saved = await diary.add(workout.toSession(rpe: result.$1, notes: result.$2));
    if (!mounted) return;
    setState(() => _saving = false);
    switch (saved) {
      case Err(:final msg):
        showMessage(context, msg); // тренировка остаётся открытой, ничего не потеряно
      case Ok(:final value):
        setState(() => _result = (session: value, records: diary.newRecordsIn(value)));
        await workout.finish();
    }
  }

  static String _clock(int seconds) =>
      '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

  void _go(int page) => _pages.animateToPage(page,
      duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);

  // на время отдыха список упражнений убран с экрана: следующая страница
  // запоминается и откроется вместе с ним
  void _goAfterRest(int page) {
    final old = _pages;
    setState(() {
      _page = page;
      _pages = PageController(initialPage: page);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _complete(WorkoutModel w, LiveExercise item, LiveSet set) {
    final empty = item.exercise.measure == Measure.time ? set.seconds == 0 : set.reps == 0;
    if (empty) {
      showMessage(context, 'Укажи, сколько получилось');
      return;
    }
    HapticFeedback.mediumImpact();
    w.toggle(item, set);
    // экран отдыха убирает список, без этого он вернулся бы на первое упражнение
    if (item.sets.any((s) => !s.done)) return _goAfterRest(w.items.indexOf(item));
    // упражнение закончено: сами переходим к следующему незаконченному
    if (item.sets.every((s) => s.done)) {
      final next = w.items.indexWhere((e) => e.sets.any((s) => !s.done));
      if (next >= 0) _goAfterRest(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = context.watch<WorkoutModel>();
    if (_result case final result?) {
      return _Summary(session: result.session, records: result.records, onClose: _leave);
    }
    if (!w.isActive) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Тренировка не начата')),
      );
    }
    final elapsed = DateTime.now().difference(w.startedAt!).inSeconds;
    final page = _page.clamp(0, w.items.length - 1);
    final item = w.items[page];
    final current = item.sets.where((s) => !s.done).firstOrNull;
    final allDone = w.doneSets == w.totalSets;
    final resting = w.restUntil != null && !allDone;
    // что делать после отдыха: это же упражнение или первое незаконченное
    final next = current != null
        ? item
        : w.items.where((e) => e.sets.any((s) => !s.done)).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Heading(_clock(elapsed)),
        actions: [
          if (!allDone)
            TextButton(onPressed: _saving ? null : _finish, child: const Text('Завершить')),
          IconButton(
              tooltip: 'Удалить тренировку',
              onPressed: _saving ? null : _cancel, icon: const Icon(LucideIcons.x)),
          const SizedBox(width: 4),
        ],
      ),
      body: resting && next != null
          ? _RestView(
              left: w.restUntil!.difference(DateTime.now()).inSeconds + 1,
              total: w.restTotal,
              next: next,
              format: _clock,
            )
          : Column(
        children: [
          // по полоске на упражнение: видно, где ты и сколько осталось
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final (i, e) in w.items.indexed)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _go(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 10),
                        child: LinearProgressIndicator(
                          value: e.sets.where((s) => s.done).length / e.sets.length,
                          minHeight: i == page ? 10 : 6,
                          borderRadius: BorderRadius.circular(5),
                          color: context.c.accent,
                          backgroundColor:
                              i == page ? context.c.border : context.c.line,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('${page + 1} из '
                  '${plural(w.items.length, 'упражнения', 'упражнений', 'упражнений')}',
                  style: TextStyle(color: context.c.muted)),
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: w.items.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (_, i) => _ExercisePage(item: w.items[i]),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: resting
                ? FilledButton(
                    key: const ValueKey('rest'),
                    onPressed: w.stopRest,
                    child: const Text('Начать подход'),
                  )
                : allDone
                    ? FilledButton(
                        key: const ValueKey('finish'),
                        onPressed: _saving ? null : _finish,
                        child: Text(_saving ? 'Сохраняем' : 'Завершить тренировку'),
                      )
                    : FilledButton.icon(
                        key: const ValueKey('done'),
                        onPressed: current == null
                            ? () => _go(w.items.indexWhere((e) => e.sets.any((s) => !s.done)))
                            : () => _complete(w, item, current),
                        icon: Icon(current == null ? LucideIcons.arrowRight : LucideIcons.check,
                            size: 24),
                        label: Text(current == null ? 'К следующему' : 'Подход готов'),
                      ),
          ),
        ),
      ),
    );
  }
}

// Отдых на весь экран: сколько осталось и что делать дальше.
class _RestView extends StatelessWidget {
  final int left;
  final int total;
  final LiveExercise next;
  final String Function(int) format;
  const _RestView(
      {required this.left, required this.total, required this.next, required this.format});

  @override
  Widget build(BuildContext context) {
    final model = context.read<WorkoutModel>();
    final text = Theme.of(context).textTheme;
    final number = next.sets.indexWhere((s) => !s.done);
    final set = next.sets[number];
    final seconds = left < 0 ? 0 : left;
    Widget shift(int by) => TextButton(
          style: TextButton.styleFrom(
            foregroundColor: context.c.text,
            backgroundColor: context.c.card,
            minimumSize: const Size(64, 56),
            padding: EdgeInsets.zero,
          ),
          onPressed: () => model.extendRest(by),
          child: Text(by > 0 ? '+$by с' : '−${-by} с'),
        );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: Column(
          children: [
            Heading('Отдых', style: text.headlineSmall?.copyWith(color: context.c.muted)),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                shift(-15),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 230),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: total == 0 ? 0 : (seconds / total).clamp(0, 1)),
                        duration: const Duration(seconds: 1),
                        builder: (_, v, child) => CustomPaint(
                          painter: RingPainter(
                            progress: v,
                            track: context.c.line,
                            // последние секунды видно краем глаза
                            fill: seconds <= 10 ? context.c.tired : context.c.accent,
                          ),
                          child: child,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(34),
                          child: FittedBox(
                            child: Text(format(seconds), style: text.displayLarge),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                shift(15),
              ],
            ),
            const SizedBox(height: 40),
            Text('Дальше подход ${number + 1} из ${next.sets.length}',
                style: TextStyle(color: context.c.muted)),
            const SizedBox(height: 4),
            Text(next.exercise.name, textAlign: TextAlign.center, style: text.titleMedium),
            const SizedBox(height: 4),
            Text(SetEntry(weight: set.weight, reps: set.reps, seconds: set.seconds).label,
                style: text.headlineMedium),
            if (next.exercise.technique.isNotEmpty) ...[
              const SizedBox(height: 40),
              MaxSays(next.exercise.technique),
            ],
          ],
        ),
      ),
    );
  }
}

class _ExercisePage extends StatelessWidget {
  final LiveExercise item;
  const _ExercisePage({required this.item});

  void _technique(BuildContext context) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(item.exercise.name),
          content: Text(item.exercise.technique),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Понятно')),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final model = context.read<WorkoutModel>();
    final text = Theme.of(context).textTheme;
    final e = item.exercise;
    final current = item.sets.where((s) => !s.done).firstOrNull;
    final muscles = {
      for (final m in RecoveryModel.loadOf(e).entries)
        m.key: Color.lerp(context.c.bodyIdle, context.c.accent, 0.3 + 0.7 * m.value)!,
      if (e.isMobility)
        for (final m in e.secondary.keys) m: context.c.blue,
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.name,
                      style: text.titleMedium
                          ?.copyWith(fontSize: 26, height: 1.15, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(item.note, style: TextStyle(color: context.c.muted)),
                  TextButton.icon(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => _technique(context),
                    icon: const Icon(LucideIcons.info, size: 20),
                    label: const Text('Техника'),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 150,
              height: 190,
              child: Center(
                child: ExerciseArt(e, view: BodyFigure.viewFor(e.muscleGroup), colors: muscles),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (final (i, s) in item.sets.indexed)
          if (identical(s, current))
            _CurrentSet(item: item, set: s, number: i + 1)
          else
            _SetRow(set: s, number: i + 1, onUndo: () => model.toggle(item, s)),
        const SizedBox(height: 4),
        Row(
          children: [
            TextButton(
                style: TextButton.styleFrom(foregroundColor: context.c.muted),
                onPressed: () => model.addSet(item),
                child: const Text('Добавить подход')),
            if (item.sets.length > 1 && !item.sets.last.done)
              TextButton(
                  style: TextButton.styleFrom(foregroundColor: context.c.muted),
                  onPressed: () => model.removeSet(item),
                  child: const Text('Убрать')),
          ],
        ),
      ],
    );
  }
}

// Сделанный подход с галочкой или будущий, тусклый.
class _SetRow extends StatelessWidget {
  final LiveSet set;
  final int number;
  final VoidCallback onUndo;
  const _SetRow({required this.set, required this.number, required this.onUndo});

  @override
  Widget build(BuildContext context) {
    final color = set.done ? context.c.text : context.c.muted;
    return Semantics(
      label: 'Подход $number${set.done ? ', выполнен' : ''}',
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        // тап по готовому подходу снимает отметку, чтобы исправить
        onTap: set.done ? onUndo : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(set.done ? LucideIcons.circleCheck : LucideIcons.circle,
                  color: set.done ? context.c.accent : context.c.border),
              const SizedBox(width: 16),
              Expanded(child: Text('Подход $number', style: TextStyle(color: color))),
              Text(SetEntry(weight: set.weight, reps: set.reps, seconds: set.seconds).label,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

// Текущий подход раскрыт: вес и повторы меняются здесь же.
class _CurrentSet extends StatelessWidget {
  final LiveExercise item;
  final LiveSet set;
  final int number;
  const _CurrentSet({required this.item, required this.set, required this.number});

  @override
  Widget build(BuildContext context) {
    final model = context.read<WorkoutModel>();
    final e = item.exercise;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: BoxDecoration(
        color: context.c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.c.accent, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Подход $number', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          if (e.measure == Measure.weight) ...[
            BigStepper(
              value: set.weight,
              step: e.equipment == 'dumbbell' ? 1 : 2.5,
              unit: 'кг',
              decimal: true,
              onChanged: (v) => model.edit(set, weight: v),
            ),
            const SizedBox(height: 16),
          ],
          if (e.measure == Measure.time)
            BigStepper(
              value: set.seconds.toDouble(),
              step: 5,
              max: 3600,
              unit: 'секунд',
              onChanged: (v) => model.edit(set, seconds: v.toInt()),
            )
          else
            BigStepper(
              value: set.reps.toDouble(),
              step: 1,
              unit: 'повторов',
              onChanged: (v) => model.edit(set, reps: v.toInt()),
            ),
        ],
      ),
    );
  }
}

// Итог сохранённой тренировки.
class _Summary extends StatelessWidget {
  final WorkoutSession session;
  final List<String> records;
  final VoidCallback onClose;
  const _Summary({required this.session, required this.records, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final week = context.watch<TodayModel>().week;
    final next = week.length > 1 ? week[1] : null;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              children: [
                Mascot(MascotPose.record, height: MediaQuery.sizeOf(context).height * 0.32),
                const SizedBox(height: 8),
                Heading(records.isEmpty ? 'Готово!' : 'Новый рекорд!', style: text.displaySmall),
                if (records.isNotEmpty) Text(records.join(', '), textAlign: TextAlign.center),
                const SizedBox(height: 32),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: StatTile(value: '${session.durationMin}', label: 'Минуты')),
                    Expanded(child: StatTile(value: '${session.setCount}', label: 'Подходы')),
                    if (session.volume > 0)
                      Expanded(
                          child: StatTile(value: '${session.volume.round()}', label: 'Поднято, кг')),
                  ],
                ),
                const SizedBox(height: 32),
                if (next != null)
                  Text(
                    switch (next.type) {
                      PlanType.strength => 'Завтра ${Coach.list(next.focus)}',
                      PlanType.recovery => 'Завтра отдыхаем',
                      PlanType.match => 'Завтра ${next.title.toLowerCase()}',
                    },
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                if (session.isPending)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text('Сохранено на телефоне, отправим при появлении сети',
                        textAlign: TextAlign.center, style: TextStyle(color: context.c.muted)),
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(onPressed: onClose, child: const Text('На главный')),
        ),
      ),
    );
  }
}

class _FinishSheet extends StatefulWidget {
  final int done;
  final int total;
  const _FinishSheet({required this.done, required this.total});

  @override
  State<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<_FinishSheet> {
  int _rpe = 7;
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  String get _label => switch (_rpe) {
        <= 3 => 'Очень легко',
        <= 5 => 'Легко',
        <= 7 => 'Нормально, запас был',
        <= 9 => 'Тяжело',
        _ => 'Предел',
      };

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Heading('Как прошло?', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('Сделано ${widget.done} из ${widget.total} подходов'),
          const SizedBox(height: 20),
          Text('Тяжесть: $_rpe из 10. $_label'),
          Slider(
            value: _rpe.toDouble(),
            min: 1,
            max: 10,
            divisions: 9,
            label: '$_rpe',
            onChanged: (v) => setState(() => _rpe = v.round()),
          ),
          Text('От оценки зависит, сколько мышцы будут восстанавливаться',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 16),
          TextField(
            controller: _notes,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Заметка (необязательно)'),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.pop(context, (_rpe, _notes.text.trim())),
            child: const Text('Сохранить в дневник'),
          ),
        ],
      ),
    );
  }
}
