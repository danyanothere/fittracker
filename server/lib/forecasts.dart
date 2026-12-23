// Журнал прогнозов. Прогноз принимается, только пока на этот день нет ответа:
// подправить его задним числом нельзя. Первый ответ записывается один раз.

import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:sqlite3/sqlite3.dart';

import 'auth.dart';
import 'db.dart';
import 'errors.dart';

const _muscles = {'Ноги', 'Спина', 'Грудь', 'Плечи', 'Руки', 'Кор'};

double? _numIn(Object? v, double min, double max) =>
    v is num && v >= min && v <= max ? v.toDouble() : null;

Map<String, Object?> _json(Row r) => {
      'date': r['day'],
      'madeAt': r['made_at'],
      'receivedAt': r['received_at'],
      'muscles': jsonDecode(r['muscles'] as String),
      'answer': r['answer'] == null ? null : jsonDecode(r['answer'] as String),
    };

/// GET /forecasts -> последние 400 дней, новые сверху
Future<Response> listForecasts(Request request) async {
  final rows = db.select(
    'SELECT * FROM forecasts WHERE user_id = ? ORDER BY day DESC LIMIT 400',
    [currentUserId(request)],
  );
  return jsonResponse({'items': rows.map(_json).toList()});
}

/// PUT /forecasts/{yyyy-MM-dd} {madeAt, muscles} -> 200 | 400 | 409 (ответ уже дан)
Future<Response> putForecast(Request request) async {
  final day = normalizeDay(request.params['day'] ?? '');
  final body = await readJsonBody(request);
  if (day == null || body == null) return validationError('Bad day or body');
  final madeAt = DateTime.tryParse('${body['madeAt']}');
  final raw = body['muscles'];
  if (madeAt == null || raw is! Map || raw.isEmpty) {
    return validationError('madeAt and muscles are required');
  }
  final muscles = <String, Object?>{};
  for (final MapEntry(:key, :value) in raw.entries) {
    if (!_muscles.contains(key) || value is! Map) return validationError('Bad muscle');
    final own = _numIn(value['own'], 0, 1);
    final standard = _numIn(value['standard'], 0, 1);
    final pace = _numIn(value['pace'], 0.1, 10);
    final telling = value['telling'];
    if (own == null || standard == null || pace == null || telling is! bool) {
      return validationError('Bad forecast');
    }
    muscles[key as String] = {
      'own': own, 'standard': standard, 'pace': pace, 'telling': telling,
    };
  }

  final userId = currentUserId(request);
  final saved = db.select(
      'SELECT * FROM forecasts WHERE user_id = ? AND day = ?', [userId, day]);
  final answered = db.select(
      'SELECT 1 FROM checkins WHERE user_id = ? AND day = ?', [userId, day]);
  if (answered.isNotEmpty) {
    // повтор после обрыва связи: тот же прогноз уже записан
    final same = saved.isNotEmpty &&
        saved.first['made_at'] == madeAt.toUtc().toIso8601String();
    return same
        ? jsonResponse(_json(saved.first))
        : apiError(409, 'CONFLICT', 'The day is already answered');
  }
  db.execute(
    'INSERT OR REPLACE INTO forecasts (user_id, day, made_at, received_at, muscles) '
    'VALUES (?, ?, ?, ?, ?)',
    [
      userId, day, madeAt.toUtc().toIso8601String(),
      DateTime.now().toUtc().toIso8601String(), jsonEncode(muscles),
    ],
  );
  return jsonResponse(_json(db.select(
      'SELECT * FROM forecasts WHERE user_id = ? AND day = ?', [userId, day]).first));
}

/// Первый ответ дня попадает в журнал и больше не меняется.
void answerForecast(int userId, String day, List<String> sore) => db.execute(
      'UPDATE forecasts SET answer = ? WHERE user_id = ? AND day = ? AND answer IS NULL',
      [jsonEncode(sore), userId, day],
    );
