// Данные, по которым приложение подбирает тренировку дня:
// анкета, самочувствие, календарь матчей и занятий другим спортом.

import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:sqlite3/sqlite3.dart';

import 'auth.dart';
import 'db.dart';
import 'errors.dart';

const _goals = {'strength', 'muscle', 'fatloss', 'endurance', 'health'};
const _equipment = {'none', 'dumbbells', 'gym'};
const _sports = {'none', 'football', 'basketball', 'running', 'swimming', 'other'};

int? _intIn(Object? v, int min, int max) =>
    v is int && v >= min && v <= max ? v : null;

// ---------------------------------------------------------------- анкета

/// GET /profile -> 200 {name, email, profile: {...} | null}
Future<Response> getProfile(Request request) async {
  final id = currentUserId(request);
  final users = db.select('SELECT name, email FROM users WHERE id = ?', [id]);
  if (users.isEmpty) return unauthorized();
  final rows = db.select('SELECT data FROM profiles WHERE user_id = ?', [id]);
  return jsonResponse({
    'name': users.first['name'],
    'email': users.first['email'],
    'profile': rows.isEmpty ? null : jsonDecode(rows.first['data'] as String),
  });
}

/// PUT /profile -> 200 как в GET | 400
Future<Response> putProfile(Request request) async {
  final body = await readJsonBody(request);
  if (body == null) return validationError('Body must be a JSON object');
  if (!_goals.contains(body['goal'])) return validationError('unknown goal');
  if (!_equipment.contains(body['equipment'])) return validationError('unknown equipment');
  if (!_sports.contains(body['sport'])) return validationError('unknown sport');
  final sex = body['sex']; // старое приложение его не присылает
  if (sex != null && sex != 'male' && sex != 'female') return validationError('unknown sex');
  final level = _intIn(body['level'], 1, 3);
  final days = _intIn(body['daysPerWeek'], 1, 7);
  final height = _intIn(body['heightCm'], 100, 250);
  final birth = _intIn(body['birthYear'], 1920, DateTime.now().year - 10);
  final weight = body['weightKg'];
  if (level == null || days == null || height == null || birth == null) {
    return validationError('level, daysPerWeek, heightCm or birthYear is out of range');
  }
  if (weight is! num || weight < 30 || weight > 300) {
    return validationError('weightKg is out of range');
  }
  db.execute(
    'INSERT OR REPLACE INTO profiles (user_id, data) VALUES (?, ?)',
    [
      currentUserId(request),
      jsonEncode({
        if (sex != null) 'sex': sex,
        'goal': body['goal'],
        'equipment': body['equipment'],
        'sport': body['sport'],
        'level': level,
        'daysPerWeek': days,
        'heightCm': height,
        'birthYear': birth,
        'weightKg': weight,
      }),
    ],
  );
  return getProfile(request);
}

// ----------------------------------------------------------- самочувствие

Map<String, Object?> _checkinJson(Row r) => {
      'date': r['day'],
      'sleep': r['sleep'],
      'energy': r['energy'],
      'sore': jsonDecode(r['sore'] as String),
      'minutes': r['minutes'],
    };

/// GET /checkins -> последние 60 дней
Future<Response> listCheckins(Request request) async {
  final rows = db.select(
    'SELECT * FROM checkins WHERE user_id = ? ORDER BY day DESC LIMIT 60',
    [currentUserId(request)],
  );
  return jsonResponse({'items': rows.map(_checkinJson).toList()});
}

/// PUT /checkins/{yyyy-MM-dd} {sleep, energy, sore, minutes} -> 200 | 400
Future<Response> putCheckin(Request request) async {
  final day = normalizeDay(request.params['day'] ?? '');
  final body = await readJsonBody(request);
  if (day == null || body == null) return validationError('Bad day or body');
  final sleep = _intIn(body['sleep'], 1, 5);
  final energy = _intIn(body['energy'], 1, 5);
  final minutes = _intIn(body['minutes'], 10, 180);
  final sore = body['sore'] ?? const [];
  if (sleep == null || energy == null || minutes == null || sore is! List) {
    return validationError('sleep and energy are 1..5, minutes are 10..180');
  }
  final userId = currentUserId(request);
  db.execute(
    'INSERT OR REPLACE INTO checkins (user_id, day, sleep, energy, sore, minutes) '
    'VALUES (?, ?, ?, ?, ?, ?)',
    [userId, day, sleep, energy, jsonEncode(sore.whereType<String>().toList()), minutes],
  );
  return jsonResponse(_checkinJson(
    db.select('SELECT * FROM checkins WHERE user_id = ? AND day = ?', [userId, day]).first,
  ));
}

// ------------------------------------------------------- календарь спорта

Map<String, Object?> _eventJson(Row r) => {
      'id': r['id'],
      'date': r['day'],
      'kind': r['kind'],
      'title': r['title'],
      'intensity': r['intensity'],
    };

/// GET /sport-events -> все события пользователя по дате
Future<Response> listEvents(Request request) async {
  final rows = db.select(
    'SELECT * FROM sport_events WHERE user_id = ? ORDER BY day ASC, id ASC',
    [currentUserId(request)],
  );
  return jsonResponse({'items': rows.map(_eventJson).toList()});
}

/// POST /sport-events {date, kind: match|training, title, intensity} -> 201 | 400
Future<Response> createEvent(Request request) async {
  final body = await readJsonBody(request);
  if (body == null) return validationError('Body must be a JSON object');
  final day = normalizeDay(stringField(body, 'date') ?? '');
  final kind = body['kind'];
  final intensity = _intIn(body['intensity'], 1, 3);
  if (day == null || intensity == null || (kind != 'match' && kind != 'training')) {
    return validationError('Bad date, kind or intensity');
  }
  db.execute(
    'INSERT INTO sport_events (user_id, day, kind, title, intensity) VALUES (?, ?, ?, ?, ?)',
    [currentUserId(request), day, kind, stringField(body, 'title') ?? '', intensity],
  );
  final row = db.select(
    'SELECT * FROM sport_events WHERE id = ?',
    [db.lastInsertRowId],
  ).first;
  return jsonResponse(_eventJson(row), status: 201);
}

/// DELETE /sport-events/{id} -> 204 | 404
Future<Response> deleteEvent(Request request) async {
  final id = int.tryParse(request.params['id'] ?? '');
  final rows = db.select(
    'SELECT id FROM sport_events WHERE id = ? AND user_id = ?',
    [id, currentUserId(request)],
  );
  if (rows.isEmpty) return notFound('Event not found');
  db.execute('DELETE FROM sport_events WHERE id = ?', [id]);
  return Response(204);
}
