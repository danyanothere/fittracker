import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../app_loader.dart';
import '../models/profile_model.dart';
import '../models/training_profile.dart';
import '../theme.dart';
import 'app_icon.dart';
import 'body_figure.dart';

// Обёртка с постоянными вкладками. Индекс знает router; состояние нужно, чтобы
// заметить возврат в приложение (новый день, появилась сеть) и сменить вкладку плавно.
class AppShell extends StatefulWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with SingleTickerProviderStateMixin {
  late final AppLifecycleListener _lifecycle;
  late final _fade = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 180), value: 1);

  static const _tabs = [
    (AppIcons.today, 'Сегодня'),
    (AppIcons.catalog, 'Каталог'),
    (AppIcons.diary, 'Дневник'),
    (AppIcons.progress, 'Прогресс'),
    (AppIcons.profile, 'Профиль'),
  ];

  @override
  void initState() {
    super.initState();
    final loader = context.read<AppLoader>();
    _lifecycle = AppLifecycleListener(onResume: loader.resume);
  }

  Sex? _cached;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sex = context.watch<ProfileModel>().profile?.sex;
    if (sex == null || sex == _cached) return;
    _cached = sex;
    BodyFigure.precache(context, sex);
  }

  @override
  void didUpdateWidget(AppShell old) {
    super.didUpdateWidget(old);
    if (old.navigationShell.currentIndex != widget.navigationShell.currentIndex) {
      _fade.forward(from: 0.3);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.navigationShell;
    final c = context.c;
    return Scaffold(
      body: FadeTransition(opacity: _fade, child: shell),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: c.background,
          border: Border(top: BorderSide(color: c.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                for (final (i, (icon, label)) in _tabs.indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == shell.currentIndex,
                      button: true,
                      child: InkResponse(
                        onTap: () =>
                            shell.goBranch(i, initialLocation: i == shell.currentIndex),
                        child: _Tab(icon: icon, label: label, active: i == shell.currentIndex),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final AppIcons icon;
  final String label;
  final bool active;
  const _Tab({required this.icon, required this.label, required this.active});

  @override
  Widget build(BuildContext context) {
    final color = active ? context.c.accent : context.c.muted;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AppIcon(icon, color: color),
        const SizedBox(height: 4),
        FittedBox(
          child: Text(label,
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: color, fontWeight: active ? FontWeight.w600 : null)),
        ),
        const SizedBox(height: 3),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 4,
          height: 4,
          decoration:
              BoxDecoration(shape: BoxShape.circle, color: active ? color : Colors.transparent),
        ),
      ],
    );
  }
}
