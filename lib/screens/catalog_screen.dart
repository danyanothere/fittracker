import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../models/catalog_model.dart';
import '../models/exercise.dart';
import '../widgets/exercise_card.dart';
import '../theme.dart';
import '../widgets/body_figure.dart';
import '../widgets/error_view.dart';

// Каталог упражнений: данные с сервера, три состояния, поиск и пагинация на сервере.
class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final model = context.watch<CatalogModel>();

    final Widget body;
    if (model.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (model.error != null) {
      body = ErrorView(
        message: model.error!,
        onRetry: () => context.read<CatalogModel>().load(),
      );
    } else {
      body = _list(context, model);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Heading('Упражнения'),
        actions: [
          IconButton(
            tooltip: 'Добавить своё упражнение',
            icon: const Icon(LucideIcons.plus),
            onPressed: () => context.push('/catalog/new'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Поиск упражнения',
                prefixIcon: Icon(LucideIcons.search),
              ),
              // поиск уходит НА СЕРВЕР
              onSubmitted: (q) => context.read<CatalogModel>().load(search: q),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: muscleGroups.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final group = muscleGroups[index];
                final selected = group == 'Все'
                    ? model.group.isEmpty
                    : model.group == group;
                return FilterChip(
                  label: Text(group),
                  selected: selected,
                  // чип фильтрует через серверный поиск
                  onSelected: (_) => context
                      .read<CatalogModel>()
                      .load(group: group == 'Все' ? '' : group),
                );
              },
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }

  // выбор группы на манекене: тап по мышце фильтрует каталог на сервере
  void _pickMuscle(BuildContext context, CatalogModel model) {
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Heading('Нажми на мышцу', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 28),
              SizedBox(
                height: 340,
                child: BodyFigure(
                  colors: {
                    if (trackedMuscles.contains(model.group)) model.group: ctx.c.accent,
                  },
                  onSelect: (g) {
                    model.load(group: g);
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _muscleCard(BuildContext context, CatalogModel model) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _pickMuscle(context, model),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
              child: Row(
                children: [
                  SizedBox(
                    height: 96,
                    child: BodyFigure(
                      colors: {
                        if (trackedMuscles.contains(model.group)) model.group: context.c.accent,
                      },
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Text('Выбрать мышцу на теле',
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  Icon(LucideIcons.chevronRight, color: context.c.muted),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _list(BuildContext context, CatalogModel model) {
    final items = model.exercises;
    if (items.isEmpty) return const Center(child: Text('Ничего не найдено'));
    return RefreshIndicator(
      onRefresh: () => context.read<CatalogModel>().load(),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        itemCount: items.length + 1 + (model.hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i == 0) return _muscleCard(context, model);
          final index = i - 1;
          if (index >= items.length) {
            // хвост: просим следующую страницу и показываем маленький спиннер
            context.read<CatalogModel>().loadMore();
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final Exercise exercise = items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ExerciseCard(
              exercise: exercise,
              onTap: () => context.push('/catalog/${exercise.id}'),
            ),
          );
        },
      ),
    );
  }
}
