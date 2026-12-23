import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/ru_date.dart';

typedef Span = (DateTime from, DateTime to);

// Сон с часов или браслета. Они пишут его в Health Connect, оттуда и читаем.
// Данные остаются на телефоне: на сервер уходит только оценка сна из опроса.
class SleepSource extends ChangeNotifier {
  bool enabled = false;
  static bool get supported => !kIsWeb && Platform.isAndroid;
  late final _health = Health();
  static const _types = [HealthDataType.SLEEP_SESSION, HealthDataType.SLEEP_AWAKE];

  Future<void> load() async =>
      enabled = (await SharedPreferences.getInstance()).getBool('sleep_source') ?? false;

  Future<void> disconnect() => _save(false);

  Future<void> _save(bool value) async {
    enabled = value;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('sleep_source', value);
  }

  // null: подключено, иначе что сказать человеку
  Future<String?> connect() async {
    if (!supported) return 'Пока работает только на Android';
    try {
      await _health.configure();
      if (await _health.getHealthConnectSdkStatus() != HealthConnectSdkStatus.sdkAvailable) {
        await _health.installHealthConnect();
        return 'Установи или обнови Health Connect и попробуй ещё раз';
      }
      if (!await _health.requestAuthorization(_types)) {
        return 'Разреши FitTrack читать сон в Health Connect';
      }
      await _save(true);
      return null;
    } catch (e) {
      debugPrint('Health Connect: $e');
      return 'Не получилось подключить Health Connect';
    }
  }

  // сон за ночь перед [day]; null, если данных нет или доступ забрали
  Future<Duration?> lastNight(DateTime day) async {
    if (!enabled || !supported) return null;
    try {
      await _health.configure();
      final (from, to) = nightOf(day);
      final points =
          await _health.getHealthDataFromTypes(types: _types, startTime: from, endTime: to);
      List<Span> spans(HealthDataType type) => [
            for (final p in points)
              if (p.type == type) (p.dateFrom, p.dateTo),
          ];
      return slept(spans(HealthDataType.SLEEP_SESSION), spans(HealthDataType.SLEEP_AWAKE));
    } catch (e) {
      debugPrint('Health Connect: $e');
      return null;
    }
  }
}

// от шести вечера накануне до двух часов дня
Span nightOf(DateTime day) {
  final d = dayOf(day);
  return (DateTime(d.year, d.month, d.day - 1, 18), DateTime(d.year, d.month, d.day, 14));
}

// Часы и телефон могут записать одну ночь дважды: пересечения считаем один раз.
Duration _total(Iterable<Span> spans) {
  final sorted = [...spans]..sort((a, b) => a.$1.compareTo(b.$1));
  var sum = Duration.zero;
  DateTime? end;
  for (final (from, to) in sorted) {
    final start = end != null && from.isBefore(end) ? end : from;
    if (to.isAfter(start)) sum += to.difference(start);
    if (end == null || to.isAfter(end)) end = to;
  }
  return sum;
}

Duration? slept(List<Span> sessions, List<Span> awake) {
  final total = _total(sessions) - _total(awake);
  return total <= Duration.zero ? null : total;
}

// часы сна в пятибалльную оценку опроса
int sleepScore(Duration d) => switch (d.inMinutes) {
      < 240 => 1,
      < 330 => 2,
      < 420 => 3,
      < 480 => 4,
      _ => 5,
    };
