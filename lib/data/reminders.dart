import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import '../domain/daily_planner.dart';

// Ежедневное напоминание с тренировкой дня. Планируется на неделю вперёд
// из прогноза и перезаписывается при каждом изменении плана.
class Reminders extends ChangeNotifier {
  late final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _enabled = false;
  int _minutes = 9 * 60; // время от начала суток
  String _scheduled = ''; // что уже запланировано, чтобы не дёргать систему зря

  bool get enabled => _enabled;
  int get hour => _minutes ~/ 60;
  int get minute => _minutes % 60;
  static bool get supported => !kIsWeb && Platform.isAndroid;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _enabled = prefs.getBool('reminder_on') ?? false;
    _minutes = prefs.getInt('reminder_minutes') ?? 9 * 60;
    if (!supported) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_fittrack'),
        ),
      );
      _ready = true;
    } on PlatformException catch (e) {
      debugPrint('Напоминания недоступны: $e');
    }
  }

  // false: пользователь не дал разрешение
  Future<bool> setEnabled(bool value) async {
    if (value && _ready) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (await android?.requestNotificationsPermission() == false) return false;
    }
    _enabled = value;
    _scheduled = '';
    (await SharedPreferences.getInstance()).setBool('reminder_on', value);
    if (!value && _ready) await _plugin.cancelAll();
    notifyListeners();
    return true;
  }

  Future<void> setTime(int hour, int minute) async {
    _minutes = hour * 60 + minute;
    _scheduled = '';
    (await SharedPreferences.getInstance()).setInt('reminder_minutes', _minutes);
    notifyListeners();
  }

  Future<void> cancelAll() async {
    _scheduled = '';
    if (_ready) await _plugin.cancelAll();
  }

  // тексты и время на ближайшие дни; отдельно от плагина, чтобы проверять тестом
  static List<({DateTime at, String title, String body})> compose(
      List<DailyPlan> week, int minutes, DateTime now, {bool skipToday = false}) {
    return [
      for (final (i, p) in week.indexed)
        if (!(i == 0 && skipToday))
          if (DateTime(p.day.year, p.day.month, p.day.day, minutes ~/ 60, minutes % 60)
              case final at when at.isAfter(now))
            (
              at: at,
              title: switch (p.type) {
                PlanType.strength => 'Тренировка дня: ${p.title}',
                PlanType.recovery => 'Сегодня восстановление',
                PlanType.match => p.title,
              },
              body: '${p.minutes} мин. ${p.items.take(3).map((e) => e.exercise.name).join(', ')}',
            ),
    ];
  }

  Future<void> schedule(List<DailyPlan> week, {required bool skipToday}) async {
    if (!_ready || !_enabled || week.isEmpty) return;
    final items = compose(week, _minutes, DateTime.now(), skipToday: skipToday);
    final key = items.toString();
    if (key == _scheduled) return;
    _scheduled = key;
    try {
      await _plugin.cancelAll();
      for (final (i, n) in items.indexed) {
        await _plugin.zonedSchedule(
          id: i,
          scheduledDate: tz.TZDateTime.from(n.at, tz.UTC),
          title: n.title,
          body: n.body,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails('daily_plan', 'Тренировка дня',
                channelDescription: 'Ежедневное предложение тренировки',
                importance: Importance.high,
                priority: Priority.high),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } on PlatformException catch (e) {
      _scheduled = '';
      debugPrint('Не удалось запланировать напоминание: $e');
    }
  }
}
