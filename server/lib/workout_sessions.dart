// Workout sessions: главная CRUD-сущность темы, на пользователя.
// Скопировано с шаблона notes.dart: список с пагинацией/поиском,
// создание с валидацией (400), get/put/delete с 404.

import 'dart:convert';
import 'dart:math';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:sqlite3/sqlite3.dart';

import 'auth.dart';
import 'db.dart';
import 'errors.dart';

Map<String, Object?> _toJson(Row row) => {
      'id': row['id'],
      'date': row['day'] ?? row['date'],
      'exercises': jsonDecode(row['exercises'] as String),
      'durationMin': row['duration_min'],
      'notes': row['notes'],
      'entries': jsonDecode(row['entries'] as String),
      'rpe': row['rpe'],
      'source': row['source'],
      'clientId': row['client_id'],
      'createdAt': row['created_at'],
    };

Row? _find(int userId, String? idParam) {
  final id = int.tryParse(idParam ?? '');
  if (id == null) return null;
  final rows = db.select(
    'SELECT * FROM workout_sessions WHERE id = ? AND user_id = ?',
    [id, userId],
  );
  return rows.isEmpty ? null : rows.first;
}

/// Проверенное тело запроса: одно и то же для POST и PUT.
class _Input {
  _Input(this.day, this.entries, this.names, this.duration, this.notes, this.rpe, this.source);
  final String day, notes, source;
  final List<Object?> entries;
  final List<String> names;
  final int duration;
  final int? rpe;
}

/// Возвращает _Input или текст ошибки (String).
Object _parse(Map<String, dynamic>? body) {
  if (body == null) return 'Body must be a JSON object';
  final day = normalizeDay(stringField(body, 'date') ?? '');
  if (day == null) return 'date must be yyyy-MM-dd';

  final entries = body['entries'] ?? const [];
  if (entries is! List) return 'entries must be a list';
  for (final e in entries) {
    if (e is! Map || e['name'] is! String || e['sets'] is! List) {
      return 'each entry needs name and sets';
    }
    for (final set in e['sets'] as List) {
      if (set is! Map) return 'set must be an object';
      for (final key in const ['weight', 'reps', 'seconds']) {
        final v = set[key];
        if (v != null && (v is! num || v < 0)) return '$key must be a non-negative number';
      }
    }
  }
  final duration = body['durationMin'] ?? 0;
  if (duration is! num || duration < 0) return 'durationMin must be a non-negative number';
  final rpe = body['rpe'];
  if (rpe != null && (rpe is! int || rpe < 1 || rpe > 10)) return 'rpe must be 1..10';

  final raw = body['exercises'];
  final names = entries.isNotEmpty
      ? [for (final e in entries) (e as Map)['name'] as String]
      : (raw is List ? raw.whereType<String>().toList() : <String>[]);
  return _Input(
    day,
    entries,
    names,
    duration.toInt(),
    body['notes'] is String ? body['notes'] as String : '',
    rpe as int?,
    body['source'] == 'daily' ? 'daily' : 'manual',
  );
}

/// GET /workout-sessions?page=1&limit=20&search= -> {items, page, limit, total}
Future<Response> listSessions(Request request) async {
  final query = request.url.queryParameters;
  final page = max(int.tryParse(query['page'] ?? '') ?? 1, 1);
  final limit = (int.tryParse(query['limit'] ?? '') ?? 20).clamp(1, 100);
  final search = query['search'] ?? '';

  const where = 'user_id = ? AND (day LIKE ? OR notes LIKE ? OR exercises LIKE ?)';
  final args = [currentUserId(request), '%$search%', '%$search%', '%$search%'];

  final total =
      db.select('SELECT COUNT(*) AS n FROM workout_sessions WHERE $where', args)
          .first['n'] as int;
  final rows = db.select(
    'SELECT * FROM workout_sessions WHERE $where ORDER BY day DESC, id DESC LIMIT ? OFFSET ?',
    [...args, limit, (page - 1) * limit],
  );

  return jsonResponse({
    'items': rows.map(_toJson).toList(),
    'page': page,
    'limit': limit,
    'total': total,
  });
}

/// POST /workout-sessions {date, entries, durationMin, notes, rpe, source, clientId} -> 201
/// Повтор с тем же clientId возвращает уже созданную запись, а не дубль.
Future<Response> createSession(Request request) async {
  final body = await readJsonBody(request);
  final input = _parse(body);
  if (input is! _Input) return validationError(input as String);
  final userId = currentUserId(request);

  final clientId = stringField(body!, 'clientId');
  if (clientId != null) {
    final same = db.select(
      'SELECT * FROM workout_sessions WHERE user_id = ? AND client_id = ?',
      [userId, clientId],
    );
    if (same.isNotEmpty) return jsonResponse(_toJson(same.first), status: 201);
  }

  db.execute(
    'INSERT INTO workout_sessions (user_id, date, day, exercises, entries, duration_min, '
    'notes, rpe, source, client_id, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
    [
      userId, input.day, input.day, jsonEncode(input.names), jsonEncode(input.entries),
      input.duration, input.notes, input.rpe, input.source, clientId, nowIso(),
    ],
  );
  final row = _find(userId, '${db.lastInsertRowId}')!;
  return jsonResponse(_toJson(row), status: 201);
}

/// GET /workout-sessions/{id} -> 200 | 404
Future<Response> getSession(Request request) async {
  final row = _find(currentUserId(request), request.params['id']);
  if (row == null) return notFound('Session not found');
  return jsonResponse(_toJson(row));
}

/// PUT /workout-sessions/{id} -> 200 | 404
Future<Response> updateSession(Request request) async {
  final row = _find(currentUserId(request), request.params['id']);
  if (row == null) return notFound('Session not found');

  final input = _parse(await readJsonBody(request));
  if (input is! _Input) return validationError(input as String);

  db.execute(
    'UPDATE workout_sessions SET date = ?, day = ?, exercises = ?, entries = ?, '
    'duration_min = ?, notes = ?, rpe = ? WHERE id = ?',
    [
      input.day, input.day, jsonEncode(input.names), jsonEncode(input.entries),
      input.duration, input.notes, input.rpe, row['id'],
    ],
  );
  final updated = _find(currentUserId(request), '${row['id']}')!;
  return jsonResponse(_toJson(updated));
}

/// DELETE /workout-sessions/{id} -> 204 | 404
Future<Response> deleteSession(Request request) async {
  final row = _find(currentUserId(request), request.params['id']);
  if (row == null) return notFound('Session not found');
  db.execute('DELETE FROM workout_sessions WHERE id = ?', [row['id']]);
  return Response(204);
}
