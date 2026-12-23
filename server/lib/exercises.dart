// Exercises: общий справочник (только чтение) и свои упражнения пользователя.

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
      'name': row['name'],
      'muscleGroup': row['muscle_group'],
      'description': row['description'],
      'technique': row['technique'],
      'equipment': row['equipment'],
      'level': row['level'],
      'secondary': jsonDecode(row['secondary'] as String),
      'measure': row['measure'],
      'compound': row['compound'] == 1,
      'startRatio': row['start_ratio'],
      'own': row['user_id'] != null,
    };

Row? _find(String? idParam, int userId) {
  final id = int.tryParse(idParam ?? '');
  if (id == null) return null;
  final rows = db.select(
      'SELECT * FROM exercises WHERE id = ? AND (user_id IS NULL OR user_id = ?)', [id, userId]);
  return rows.isEmpty ? null : rows.first;
}

/// GET /exercises?page=1&limit=20&search=&group= -> {items, page, limit, total}
Future<Response> listExercises(Request request) async {
  final query = request.url.queryParameters;
  final page = max(int.tryParse(query['page'] ?? '') ?? 1, 1);
  final limit = (int.tryParse(query['limit'] ?? '') ?? 20).clamp(1, 100);
  final search = (query['search'] ?? '').trim().toLowerCase();
  final group = query['group'] ?? '';

  // LIKE в SQLite не различает регистр только для латиницы ("жим" не находил
  // "Жим"), поэтому небольшой справочник фильтруем в Dart.
  final found = db.select(
    'SELECT * FROM exercises WHERE user_id IS NULL OR user_id = ? '
    'ORDER BY user_id IS NULL, id ASC', // свои сверху
    [currentUserId(request)],
  ).where((r) {
    if (group.isNotEmpty && r['muscle_group'] != group) return false;
    return search.isEmpty ||
        (r['name'] as String).toLowerCase().contains(search) ||
        (r['muscle_group'] as String).toLowerCase().contains(search);
  }).toList();

  return jsonResponse({
    'items': found.skip((page - 1) * limit).take(limit).map(_toJson).toList(),
    'page': page,
    'limit': limit,
    'total': found.length,
  });
}

/// GET /exercises/{id} -> 200 exercise | 404
Future<Response> getExercise(Request request) async {
  final row = _find(request.params['id'], currentUserId(request));
  if (row == null) return notFound('Exercise not found');
  return jsonResponse(_toJson(row));
}

const _groups = {'Ноги', 'Грудь', 'Спина', 'Плечи', 'Руки', 'Кор', 'Всё тело', 'Мобильность'};
const _equipment = {'none', 'dumbbell', 'barbell', 'machine', 'bar'};
const _measures = {'weight', 'reps', 'time'};

/// POST /exercises {name, muscleGroup, equipment, measure, technique?} -> 201 | 400 | 409
Future<Response> createExercise(Request request) async {
  final body = await readJsonBody(request);
  if (body == null) return validationError('Body must be a JSON object');
  final userId = currentUserId(request);
  final name = stringField(body, 'name');
  final technique = stringField(body, 'technique') ?? '';
  final group = body['muscleGroup'], equipment = body['equipment'], measure = body['measure'];
  if (name == null || name.length > 80 || technique.length > 1000 ||
      !_groups.contains(group) || !_equipment.contains(equipment) || !_measures.contains(measure)) {
    return validationError('name, muscleGroup, equipment or measure is wrong');
  }
  // дневник ищет историю и по названию, поэтому двух одинаковых быть не должно
  final taken = db.select(
    'SELECT name FROM exercises WHERE user_id IS NULL OR user_id = ?', [userId],
  ).any((r) => (r['name'] as String).toLowerCase() == name.toLowerCase());
  if (taken) return apiError(409, 'EXERCISE_EXISTS', 'Exercise with this name already exists');
  db.execute(
    'INSERT INTO exercises (user_id, name, muscle_group, technique, equipment, measure, start_ratio) '
    'VALUES (?, ?, ?, ?, ?, ?, ?)',
    // осторожный стартовый вес: дальше он идёт по записям в дневнике
    [userId, name, group, technique, equipment, measure, measure == 'weight' ? 0.1 : 0],
  );
  return jsonResponse(_toJson(_find('${db.lastInsertRowId}', userId)!), status: 201);
}

/// DELETE /exercises/{id} -> 204 | 404. Удалить можно только своё.
Future<Response> deleteExercise(Request request) async {
  db.execute('DELETE FROM exercises WHERE id = ? AND user_id = ?',
      [int.tryParse(request.params['id'] ?? ''), currentUserId(request)]);
  return db.updatedRows == 0 ? notFound('Exercise not found') : Response(204);
}
