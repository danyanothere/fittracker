import 'dart:math';
import 'api_client.dart';
import 'local_store.dart';
import 'result.dart';
import 'session_repository.dart';
import '../models/workout_session.dart';

// Тренировки на сервере + очередь на телефоне.
// Нет сети: тренировка попадает в очередь и уходит на сервер при следующей
// загрузке. clientId не даёт серверу записать её дважды.
class HttpSessionRepository implements SessionRepository {
  HttpSessionRepository(this.api, this.store);
  final ApiClient api;
  final LocalStore store;
  static const _cache = 'sessions';
  static const _outbox = 'sessions_outbox';
  static final _random = Random.secure();

  static WorkoutSession _one(dynamic j) => WorkoutSession.fromJson(j as Map<String, dynamic>);

  // по байту: в браузере 1 << 32 равно нулю, и большое число там не получить
  static String _newClientId() =>
      List.generate(16, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join();

  Future<List<WorkoutSession>> _read(String key) async =>
      (await store.readList(key)).map(WorkoutSession.fromJson).toList();

  Future<void> _write(String key, List<WorkoutSession> items) =>
      store.write(key, items.map((s) => s.toJson()).toList());

  @override
  Future<Result<SessionList>> fetchAll() async {
    await _flush();
    final all = <WorkoutSession>[];
    for (var page = 1;; page++) {
      final result = await api.get(
        '/workout-sessions',
        (j) => (j['items'] as List).map(_one).toList(),
        query: {'page': '$page', 'limit': '100'},
      );
      switch (result) {
        case Ok(:final value):
          all.addAll(value);
          if (value.length < 100) {
            await _write(_cache, all);
            return Ok((items: _merge(await _read(_outbox), all), fromCache: false));
          }
        case Err(:final msg, :final offline):
          // null: кэша нет вообще (первый запуск без сети), это честная ошибка
          final hasCache = await store.read(_cache) != null;
          final pending = await _read(_outbox);
          if (!offline || (!hasCache && pending.isEmpty)) return Err(msg, offline: offline);
          return Ok((items: _merge(pending, await _read(_cache)), fromCache: true));
      }
    }
  }

  static List<WorkoutSession> _merge(List<WorkoutSession> pending, List<WorkoutSession> saved) {
    final known = {for (final s in saved) ?s.clientId};
    return [...pending.where((s) => !known.contains(s.clientId)), ...saved]
      ..sort((a, b) => b.day.compareTo(a.day));
  }

  @override
  Future<Result<WorkoutSession>> create(WorkoutSession session) async {
    final draft = session.copyWith(clientId: session.clientId ?? _newClientId());
    final result = await api.post('/workout-sessions', draft.toJson(), _one);
    switch (result) {
      case Ok(:final value):
        await _write(_cache, [value, ...await _read(_cache)]);
        return result;
      case Err(offline: true):
        final pending = await _read(_outbox);
        // отрицательный id: запись живёт только на телефоне
        final minId = pending.fold(0, (m, s) => s.id < m ? s.id : m);
        final local = draft.copyWith(id: minId - 1);
        await _write(_outbox, [...pending, local]);
        return Ok(local);
      case Err():
        return result;
    }
  }

  @override
  Future<Result<void>> delete(int id) async {
    if (id < 0) {
      await _write(_outbox, (await _read(_outbox)).where((s) => s.id != id).toList());
      return const Ok(null);
    }
    final result = await api.delete('/workout-sessions/$id');
    if (result is Ok) {
      await _write(_cache, (await _read(_cache)).where((s) => s.id != id).toList());
    }
    return result;
  }

  // отправка очереди; при первом же обрыве останавливаемся
  Future<void> _flush() async {
    for (final s in await _read(_outbox)) {
      final result = await api.post('/workout-sessions', s.toJson(), _one);
      if (result case Err(offline: true)) return;
      if (result is Ok) {
        // очередь перечитывается: за время запроса в неё могли добавить
        final rest = (await _read(_outbox)).where((x) => x.clientId != s.clientId).toList();
        await _write(_outbox, rest);
      }
    }
  }
}
