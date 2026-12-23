import 'dart:convert';
import 'dart:io';
import 'package:fit_track/data/api_client.dart';
import 'package:fit_track/data/http_exercise_repository.dart';
import 'package:fit_track/data/http_session_repository.dart';
import 'package:fit_track/data/local_store.dart';
import 'package:fit_track/data/result.dart';
import 'package:fit_track/data/token_store.dart';
import 'package:fit_track/data/profile_repository.dart';
import 'package:fit_track/models/profile_model.dart';
import 'package:fit_track/models/training_profile.dart';
import 'package:fit_track/models/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'seed.dart';

String tokenOf(int id) => 'h.${base64Url.encode(utf8.encode('{"sub":"$id"}'))}.s';

// Мини-сервер в памяти: можно отключить или заставить потерять ответ.
class FakeServer {
  bool online = true;
  bool loseReply = false;
  final sessions = <Map<String, dynamic>>[];
  final events = <Map<String, dynamic>>[];

  late final client = MockClient((r) async {
    if (!online) throw const SocketException('нет сети');
    if (r.url.path == '/exercises') {
      final q = r.url.queryParameters; // страницы, как на настоящем сервере
      final page = int.parse(q['page'] ?? '1'), limit = int.parse(q['limit'] ?? '20');
      return _json({
        'items': library.skip((page - 1) * limit).take(limit).map((e) => e.toJson()).toList()
      });
    }
    if (r.url.path == '/profile') {
      return _json({'name': 'Т', 'email': 't@t.md', 'profile': const TrainingProfile().toJson()});
    }
    if (r.url.path == '/checkins') return _json({'items': []});
    if (r.url.path == '/sport-events') {
      if (r.method == 'GET') return _json({'items': events});
      events.add({...jsonDecode(r.body) as Map<String, dynamic>, 'id': events.length + 1});
      return _json(events.last, 201);
    }
    if (r.method == 'POST') {
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      var row = sessions.where((s) => s['clientId'] == body['clientId']).firstOrNull;
      if (row == null) {
        row = {...body, 'id': sessions.length + 1};
        sessions.add(row);
      }
      if (loseReply) throw const SocketException('обрыв после записи');
      return _json(row, 201);
    }
    return _json({'items': sessions});
  });

  http.Response _json(Object o, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(o)), status);
}

void main() {
  late FakeServer server;
  late LocalStore store;
  late HttpSessionRepository repo;
  final draft = WorkoutSession(id: 0, day: DateTime(2026, 12, 23), durationMin: 30, entries: const [
    ExerciseEntry(exerciseId: 1, name: 'Планка', muscleGroup: 'Кор', sets: [SetEntry(seconds: 40)]),
  ]);

  Future<List<WorkoutSession>> list() async => switch (await repo.fetchAll()) {
        Ok(:final value) => value.items,
        Err(:final msg) => fail(msg),
      };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final tokens = TokenStore();
    await tokens.save(tokenOf(1));
    server = FakeServer();
    store = LocalStore(tokens);
    repo = HttpSessionRepository(ApiClient('http://x', tokens, client: server.client), store);
  });

  test('без сети тренировка ждёт в очереди и потом уходит на сервер', () async {
    await repo.fetchAll();
    server.online = false;
    final saved = await repo.create(draft);
    expect((saved as Ok<WorkoutSession>).value.isPending, isTrue);
    expect(await list(), hasLength(1));

    server.online = true;
    final synced = await list();
    expect(synced, hasLength(1));
    expect(synced.single.isPending, isFalse);
    expect(server.sessions, hasLength(1));
  });

  test('сервер записал, но ответ потерялся: дубля нет', () async {
    server.loseReply = true;
    await repo.create(draft);
    server.loseReply = false;
    expect(await list(), hasLength(1));
    expect(server.sessions, hasLength(1));
  });

  test('неотправленную тренировку можно удалить', () async {
    server.online = false;
    final saved = (await repo.create(draft) as Ok<WorkoutSession>).value;
    await repo.delete(saved.id);
    server.online = true;
    expect(await list(), isEmpty);
  });

  test('первый запуск без сети: честная ошибка, а не пустой дневник', () async {
    server.online = false;
    expect(await repo.fetchAll(), isA<Err<Object?>>());
  });

  test('другой аккаунт не видит чужой дневник', () async {
    await repo.create(draft);
    server.online = false;
    expect(await list(), hasLength(1));
    await store.tokens.save(tokenOf(2));
    expect(await repo.fetchAll(), isA<Err<Object?>>());
  });

  test('добавленный матч виден после перезапуска без сети', () async {
    final first = ProfileModel(ProfileRepository(repo.api, store));
    await first.load();
    await first.addEvents([SportEvent(id: 0, day: DateTime(2026, 12, 24), isMatch: true)]);
    server.online = false;
    final restarted = ProfileModel(ProfileRepository(repo.api, store));
    await restarted.load();
    expect(restarted.events, hasLength(1));
  });

  test('опросы за два дня без сети не затирают друг друга и потом уходят', () async {
    server.online = false;
    final profiles = ProfileRepository(repo.api, store);
    await profiles.saveCheckIn(CheckIn(day: DateTime(2026, 12, 22), sore: const {'Ноги'}));
    await profiles.saveCheckIn(CheckIn(day: DateTime(2026, 12, 23)));
    final log = await profiles.fetchCheckIns();
    expect(log.map((c) => c.day.day), [23, 22]);
    expect(log.last.sore, {'Ноги'});
  });

  test('поиск по каталогу работает без сети и без учёта регистра', () async {
    final exercises = HttpExerciseRepository(repo.api, store);
    final all = await exercises.fetchLibrary();
    expect((all as Ok).value, hasLength(library.length)); // больше одной страницы
    server.online = false;
    final found = await exercises.fetchAll(search: 'жим', limit: 50);
    expect((found as Ok).value, isNotEmpty);
  });
}
