// SQLite setup. The database file is created automatically on first start.
//
// To add your own entity: add a CREATE TABLE below, then copy the pattern
// of lib/notes.dart for its routes.

import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'exercise_seed.dart';

/// The single database connection, opened once at startup by [initDb].
late final Database db;

/// Opens (and creates, on first run) the database and its schema.
void initDb(String path) {
  db = sqlite3.open(path);
  db.execute('''
    CREATE TABLE IF NOT EXISTS users (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      email         TEXT    NOT NULL UNIQUE,
      password_hash TEXT    NOT NULL,
      name          TEXT    NOT NULL,
      created_at    TEXT    NOT NULL
    );

    CREATE TABLE IF NOT EXISTS notes (
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id    INTEGER NOT NULL REFERENCES users (id),
      title      TEXT    NOT NULL,
      content    TEXT    NOT NULL DEFAULT '',
      created_at TEXT    NOT NULL
    );

    CREATE TABLE IF NOT EXISTS files (
      id         INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id    INTEGER NOT NULL REFERENCES users (id),
      name       TEXT    NOT NULL,
      mime_type  TEXT    NOT NULL,
      size       INTEGER NOT NULL,
      path       TEXT    NOT NULL,
      created_at TEXT    NOT NULL
    );

    -- FitTrack: справочник упражнений (общий для всех, только чтение)
    CREATE TABLE IF NOT EXISTS exercises (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      name         TEXT    NOT NULL,
      muscle_group TEXT    NOT NULL,
      description  TEXT    NOT NULL DEFAULT '',
      technique    TEXT    NOT NULL DEFAULT ''
    );

    -- FitTrack: тренировки пользователя (на пользователя, полный CRUD)
    CREATE TABLE IF NOT EXISTS workout_sessions (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id      INTEGER NOT NULL REFERENCES users (id),
      date         TEXT    NOT NULL,
      exercises    TEXT    NOT NULL DEFAULT '[]',
      duration_min INTEGER NOT NULL DEFAULT 0,
      notes        TEXT    NOT NULL DEFAULT '',
      created_at   TEXT    NOT NULL
    );

    -- FitTrack: анкета для подбора тренировок (одна на пользователя)
    CREATE TABLE IF NOT EXISTS profiles (
      user_id INTEGER PRIMARY KEY REFERENCES users (id),
      data    TEXT    NOT NULL
    );

    -- FitTrack: самочувствие, одна запись на день
    CREATE TABLE IF NOT EXISTS checkins (
      user_id INTEGER NOT NULL REFERENCES users (id),
      day     TEXT    NOT NULL,
      sleep   INTEGER NOT NULL,
      energy  INTEGER NOT NULL,
      sore    TEXT    NOT NULL DEFAULT '[]',
      minutes INTEGER NOT NULL,
      PRIMARY KEY (user_id, day)
    );

    -- FitTrack: матчи и тренировки по другому спорту
    CREATE TABLE IF NOT EXISTS sport_events (
      id        INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id   INTEGER NOT NULL REFERENCES users (id),
      day       TEXT    NOT NULL,
      kind      TEXT    NOT NULL,
      title     TEXT    NOT NULL DEFAULT '',
      intensity INTEGER NOT NULL DEFAULT 2
    );

    -- FitTrack: замеры тела, одна запись на день
    CREATE TABLE IF NOT EXISTS measurements (
      user_id INTEGER NOT NULL REFERENCES users (id),
      day     TEXT    NOT NULL,
      weight  REAL,
      waist   REAL,
      chest   REAL,
      hips    REAL,
      arm     REAL,
      thigh   REAL,
      PRIMARY KEY (user_id, day)
    );

    -- FitTrack: прогнозы болезненности, записанные до ответа
    CREATE TABLE IF NOT EXISTS forecasts (
      user_id     INTEGER NOT NULL REFERENCES users (id),
      day         TEXT    NOT NULL,
      made_at     TEXT    NOT NULL,
      received_at TEXT    NOT NULL,
      muscles     TEXT    NOT NULL,
      answer      TEXT,
      PRIMARY KEY (user_id, day)
    );

    -- FitTrack: коды восстановления пароля (хранится только хеш)
    CREATE TABLE IF NOT EXISTS password_resets (
      user_id   INTEGER PRIMARY KEY REFERENCES users (id),
      code_hash TEXT    NOT NULL,
      sent_at   INTEGER NOT NULL,
      attempts  INTEGER NOT NULL DEFAULT 0
    );
  ''');

  _migrate();
  _seedExercises();
}

/// Добавляет колонку, если её ещё нет: старая база не теряется, а дополняется.
void _addColumn(String table, String column, String definition) {
  final exists = db
      .select('PRAGMA table_info($table)')
      .any((r) => r['name'] == column);
  if (!exists) db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
}

void _migrate() {
  // NULL: общий справочник, иначе упражнение видит только его автор
  _addColumn('exercises', 'user_id', 'INTEGER');
  // токены, выданные раньше этого времени (секунды), не принимаются
  _addColumn('users', 'valid_from', 'INTEGER NOT NULL DEFAULT 0');
  _addColumn('users', 'avatar', 'TEXT'); // PNG в base64
  _addColumn('exercises', 'equipment', "TEXT NOT NULL DEFAULT 'none'");
  _addColumn('exercises', 'level', 'INTEGER NOT NULL DEFAULT 1');
  _addColumn('exercises', 'secondary', "TEXT NOT NULL DEFAULT '{}'");
  _addColumn('exercises', 'measure', "TEXT NOT NULL DEFAULT 'reps'");
  _addColumn('exercises', 'compound', 'INTEGER NOT NULL DEFAULT 0');
  _addColumn('exercises', 'start_ratio', 'REAL NOT NULL DEFAULT 0');

  _addColumn('workout_sessions', 'day', 'TEXT'); // дата в ISO, для сортировки
  _addColumn('workout_sessions', 'entries', "TEXT NOT NULL DEFAULT '[]'");
  _addColumn('workout_sessions', 'rpe', 'INTEGER');
  _addColumn('workout_sessions', 'source', "TEXT NOT NULL DEFAULT 'manual'");
  _addColumn('workout_sessions', 'client_id', 'TEXT');
  // повторная отправка из офлайн-очереди не создаёт дубль
  db.execute('CREATE UNIQUE INDEX IF NOT EXISTS idx_sessions_client '
      'ON workout_sessions (user_id, client_id)');

  // старые записи хранят дату текстом ("23 октября 2026")
  for (final r in db.select('SELECT id, date FROM workout_sessions WHERE day IS NULL')) {
    final day = normalizeDay(r['date'] as String);
    if (day != null) {
      db.execute('UPDATE workout_sessions SET day = ? WHERE id = ?', [day, r['id']]);
    }
  }
}

const _ruMonths = [
  'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
  'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
];

/// "2026-10-23", "23.10.2026" или "23 октября 2026" -> "2026-10-23"; иначе null.
String? normalizeDay(String raw) {
  final text = raw.trim();
  final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
  final dotted = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(text);
  int? y, m, d;
  if (dotted != null) {
    d = int.parse(dotted[1]!);
    m = int.parse(dotted[2]!);
    y = int.parse(dotted[3]!);
  } else if (iso != null) {
    y = int.parse(iso[1]!);
    m = int.parse(iso[2]!);
    d = int.parse(iso[3]!);
  } else {
    final parts = text.split(RegExp(r'\s+'));
    if (parts.length != 3) return null;
    d = int.tryParse(parts[0]);
    m = _ruMonths.indexOf(parts[1]) + 1;
    y = int.tryParse(parts[2]);
  }
  if (y == null || m == 0 || d == null) return null;
  final date = DateTime.utc(y, m, d);
  if (date.month != m || date.day != d) return null; // 31 февраля
  return date.toIso8601String().substring(0, 10);
}

/// Справочник приводится к exercise_seed.dart: новые добавляются,
/// существующие обновляются по имени (id не меняются).
void _seedExercises() {
  final ids = <String, int>{
    for (final r in db.select('SELECT id, name FROM exercises WHERE user_id IS NULL'))
      r['name'] as String: r['id'] as int,
  };
  for (final e in exerciseSeed) {
    final values = <Object?>[
      e.group, e.description, e.technique, e.equipment, e.level,
      jsonEncode(e.secondary), e.measure, e.compound ? 1 : 0, e.startRatio,
    ];
    final id = ids[e.name];
    if (id == null) {
      db.execute(
        'INSERT INTO exercises (muscle_group, description, technique, equipment, '
        'level, secondary, measure, compound, start_ratio, name) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [...values, e.name],
      );
    } else {
      db.execute(
        'UPDATE exercises SET muscle_group = ?, description = ?, technique = ?, '
        'equipment = ?, level = ?, secondary = ?, measure = ?, compound = ?, '
        'start_ratio = ? WHERE id = ?',
        [...values, id],
      );
    }
  }
}

/// Current UTC time in ISO-8601, the format used for all timestamps.
String nowIso() => DateTime.now().toUtc().toIso8601String();
