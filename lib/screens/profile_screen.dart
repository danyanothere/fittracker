import 'package:flutter/material.dart';
import '../theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../app_loader.dart';
import '../data/auth_api.dart';
import '../data/reminders.dart';
import '../data/sleep_source.dart';
import '../models/app_settings.dart';
import '../models/profile_model.dart';
import '../models/training_profile.dart';
import '../utils/ru_date.dart';
import '../widgets/app_icon.dart';
import '../widgets/error_view.dart';
import '../widgets/section_card.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final ok = await confirm(context, 'Выйти из аккаунта?', 'Придётся войти заново.', 'Выйти');
    if (!ok || !context.mounted) return;
    final loader = context.read<AppLoader>();
    await context.read<AuthApi>().logout(); // token стирается из prefs
    if (context.mounted) context.go('/login');
    loader.leave();
  }

  static String _initials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2)
      .map((w) => String.fromCharCode(w.runes.first).toUpperCase())
      .join();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final model = context.watch<ProfileModel>();
    final reminders = context.watch<Reminders>();
    final settings = context.watch<AppSettings>();
    final sleep = context.watch<SleepSource>();
    final account = model.account;
    final p = model.profile;
    final next = model.upcoming().firstOrNull;
    final time = '${reminders.hour.toString().padLeft(2, '0')}:'
        '${reminders.minute.toString().padLeft(2, '0')}';

    const tile = EdgeInsets.symmetric(horizontal: 20, vertical: 8);

    return Scaffold(
      appBar: AppBar(title: const Heading('Профиль')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          if (account == null)
            model.error != null
                ? ErrorView(message: model.error!, onRetry: model.load)
                : const Center(child: CircularProgressIndicator())
          else
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(18),
                leading: CircleAvatar(
                  radius: 28,
                  backgroundColor: scheme.primaryContainer,
                  child: Text(_initials(account.name),
                      style: TextStyle(
                          fontWeight: FontWeight.w700, color: scheme.onPrimaryContainer)),
                ),
                title: Text(account.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 20)),
                subtitle: Text(account.email),
              ),
            ),
          const SizedBox(height: 24),
          Card(
            child: Column(
              children: [
                if (p != null)
                  ListTile(
                    contentPadding: tile,
                    leading: const AppIcon(AppIcons.profile),
                    title: const Text('Анкета'),
                    subtitle: Text('${p.goal.label}, ${p.equipment.label.toLowerCase()}, '
                        '${p.daysPerWeek} в неделю'),
                    trailing: const Icon(LucideIcons.chevronRight),
                    onTap: () => context.push('/profile/edit'),
                  ),
                ListTile(
                  contentPadding: tile,
                  leading: const AppIcon(AppIcons.match),
                  title: const Text('Матчи и спорт'),
                  subtitle: Text(next == null
                      ? (p?.sport ?? Sport.none) == Sport.none
                          ? 'Спорт не выбран'
                          : 'Событий нет'
                      : '${next.label}, ${formatRuShort(next.day)}'),
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () => context.push('/profile/calendar'),
                ),
                ListTile(
                  contentPadding: tile,
                  leading: const Icon(LucideIcons.ruler),
                  title: const Text('Замеры тела'),
                  subtitle: const Text('Вес, талия, грудь, бёдра'),
                  trailing: const Icon(LucideIcons.chevronRight),
                  onTap: () => context.push('/profile/measurements'),
                ),
                SwitchListTile(
                  contentPadding: tile,
                  secondary: const Icon(LucideIcons.watch),
                  title: const Text('Сон с часов'),
                  subtitle: const Text('Через Health Connect'),
                  value: sleep.enabled,
                  onChanged: (v) async {
                    final problem = v ? await sleep.connect() : null;
                    if (!v) await sleep.disconnect();
                    if (problem != null && context.mounted) showMessage(context, problem);
                  },
                ),
                SwitchListTile(
                  contentPadding: tile,
                  secondary: const Icon(LucideIcons.bell),
                  title: const Text('Напоминание о тренировке дня'),
                  value: reminders.enabled,
                  onChanged: (v) async {
                    if (!await reminders.setEnabled(v) && context.mounted) {
                      showMessage(context, 'Разреши уведомления в настройках телефона');
                    }
                  },
                ),
                if (reminders.enabled)
                  ListTile(
                    contentPadding: tile,
                    leading: const AppIcon(AppIcons.time),
                    title: const Text('Время'),
                    trailing: Text(time, style: Theme.of(context).textTheme.titleMedium),
                    onTap: () async {
                      final t = await showTimePicker(
                        context: context,
                        initialTime: TimeOfDay(hour: reminders.hour, minute: reminders.minute),
                      );
                      if (t != null) await reminders.setTime(t.hour, t.minute);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: ThemeMode.dark, label: Text('Тёмная')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Светлая')),
                      ButtonSegment(value: ThemeMode.system, label: Text('Авто')),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (s) => settings.setTheme(s.first),
                  ),
                ),
                SwitchListTile(
                  contentPadding: tile,
                  secondary: const Icon(LucideIcons.accessibility),
                  title: const Text('Узоры на мышцах'),
                  subtitle: const Text('Если трудно различать цвета'),
                  value: settings.patterns,
                  onChanged: settings.setPatterns,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          if (account != null)
            TextButton.icon(
              onPressed: () => context.push('/reset', extra: account.email),
              icon: const Icon(LucideIcons.keyRound),
              label: const Text('Сменить пароль'),
            ),
          TextButton.icon(
            onPressed: () => _logout(context),
            icon: const Icon(LucideIcons.logOut),
            label: const Text('Выйти'),
            style: TextButton.styleFrom(foregroundColor: scheme.error),
          ),
          const SizedBox(height: 24),
          Text(
            'Рекомендации считаются по упрощённой модели и не заменяют врача или тренера.',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
