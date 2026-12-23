// Замеры тела: одна запись на день, каждое поле можно пропустить.

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'auth.dart';
import 'db.dart';
import 'errors.dart';

/// Поле -> допустимые значения (кг для веса, см для остального).
const _ranges = <String, (double, double)>{
  'weight': (30, 300),
  'waist': (40, 200),
  'chest': (50, 200),
  'hips': (50, 200),
  'arm': (15, 80),
  'thigh': (25, 120),
};

/// GET /measurements -> от новых к старым
Future<Response> listMeasurements(Request request) async {
  final rows = db.select(
    'SELECT * FROM measurements WHERE user_id = ? ORDER BY day DESC',
    [currentUserId(request)],
  );
  return jsonResponse({
    'items': [
      for (final r in rows)
        {
          'date': r['day'],
          for (final f in _ranges.keys)
            if (r[f] != null) f: r[f],
        },
    ],
  });
}

/// PUT /measurements/{yyyy-MM-dd} {weight?, waist?, ...} -> 200 | 400
Future<Response> putMeasurement(Request request) async {
  final day = normalizeDay(request.params['day'] ?? '');
  final body = await readJsonBody(request);
  if (day == null || body == null) return validationError('Bad day or body');
  final values = <String, double?>{};
  for (final MapEntry(key: field, value: (low, high)) in _ranges.entries) {
    final v = body[field];
    if (v == null) {
      values[field] = null;
    } else if (v is num && v >= low && v <= high) {
      values[field] = v.toDouble();
    } else {
      return validationError('$field must be $low..$high');
    }
  }
  if (values.values.every((v) => v == null)) return validationError('No values');
  db.execute(
    'INSERT OR REPLACE INTO measurements (user_id, day, ${_ranges.keys.join(', ')}) '
    'VALUES (?, ?, ${List.filled(_ranges.length, '?').join(', ')})',
    [currentUserId(request), day, ...values.values],
  );
  return jsonResponse({
    'date': day,
    for (final e in values.entries)
      if (e.value != null) e.key: e.value,
  });
}

/// DELETE /measurements/{yyyy-MM-dd} -> 204 | 404
Future<Response> deleteMeasurement(Request request) async {
  final day = normalizeDay(request.params['day'] ?? '');
  db.execute('DELETE FROM measurements WHERE user_id = ? AND day = ?',
      [currentUserId(request), day]);
  return db.updatedRows == 0 ? notFound() : Response(204);
}
