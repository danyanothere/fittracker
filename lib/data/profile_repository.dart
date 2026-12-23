import 'dart:convert';
import 'dart:typed_data';
import 'api_client.dart';
import 'local_store.dart';
import 'result.dart';
import '../models/forecast.dart';
import '../models/measurement.dart';
import '../models/training_profile.dart';
import '../utils/ru_date.dart';

typedef Account = ({String name, String email, Uint8List? avatar, TrainingProfile? profile});

// Анкета, самочувствие и календарь спорта: всё, что нужно для подбора плана.
class ProfileRepository {
  ProfileRepository(this.api, this.store);
  final ApiClient api;
  final LocalStore store;

  static Account _account(dynamic j) => (
        name: j['name'] as String,
        email: j['email'] as String,
        avatar: j['avatar'] == null ? null : base64Decode(j['avatar'] as String),
        profile: j['profile'] == null
            ? null
            : TrainingProfile.fromJson(j['profile'] as Map<String, dynamic>),
      );

  // ответ сервера кладём в кэш; без сети отдаём последний сохранённый
  Future<Result<T>> _cached<T>(String key, String path, T Function(dynamic) parse) async {
    final result = await api.get<Object?>(path, (j) => j);
    switch (result) {
      case Ok(:final value):
        final T parsed;
        try {
          parsed = parse(value);
        } on TypeError {
          return const Err('Сервер прислал непонятный ответ');
        }
        await store.write(key, value);
        return Ok(parsed);
      case Err(:final msg, :final offline):
        final saved = offline ? await store.read(key) : null;
        return saved == null ? Err(msg, offline: offline) : Ok(parse(saved));
    }
  }

  Future<Result<Account>> fetchAccount() => _cached('account', '/profile', _account);

  Future<Result<Account>> saveProfile(TrainingProfile p) => _putAccount('/profile', p.toJson());

  Future<Result<Account>> saveAccount(String name, Uint8List? avatar) => _putAccount(
      '/account', {'name': name, 'avatar': avatar == null ? null : base64Encode(avatar)});

  Future<Result<Account>> _putAccount(String path, Object body) async {
    final result = await api.put<Object?>(path, body, (j) => j);
    switch (result) {
      case Ok(:final value):
        await store.write('account', value);
        return Ok(_account(value));
      case Err(:final msg, :final offline):
        return Err(msg, offline: offline);
    }
  }

  // Самочувствие сначала сохраняется на телефоне: план дня не ждёт сеть.
  // Хранится история: по ней приложение учится, как восстанавливается человек.
  Future<void> saveCheckIn(CheckIn c) async {
    final json = {...c.toJson(), 'synced': false};
    final log = await store.readList('checkins');
    await store.write('checkins', [
      json,
      for (final e in log)
        if (e['date'] != json['date']) e,
    ].take(_historyDays).toList());
    // первый ответ дня закрывает прогноз; правка опроса его уже не меняет
    await store.write('forecasts', [
      for (final f in await store.readList('forecasts'))
        f['date'] == json['date'] ? {...f, 'answer': f['answer'] ?? json['sore']} : f,
    ]);
    await _pushCheckIns();
  }

  static const _historyDays = 60;
  static const _forecastDays = 400;

  // Пока ответа нет, прогноз можно пересчитать; после ответа он заморожен.
  Future<void> saveForecast(DayForecast f) async {
    final json = {...f.toJson(), 'synced': false};
    final log = await store.readList('forecasts');
    if (log.any((e) => e['date'] == json['date'] && e['answer'] != null)) return;
    await store.write('forecasts', [
      json,
      for (final e in log)
        if (e['date'] != json['date']) e,
    ].take(_forecastDays).toList());
  }

  // Сервер принимает прогноз только до ответа, поэтому он уходит первым.
  Future<void> _pushForecasts() async {
    for (final e in await store.readList('forecasts')) {
      if (e['synced'] == true || e['answer'] == null) continue;
      final result = await api.put<Object?>('/forecasts/${e['date']}', e, (j) => j);
      if (result case Err(offline: true)) return;
      await store.write('forecasts', [
        for (final x in await store.readList('forecasts'))
          x['date'] == e['date'] ? {...x, 'synced': true} : x,
      ]);
    }
  }

  Future<List<DayForecast>> fetchForecasts() async {
    final result = await api.get('/forecasts',
        (j) => (j['items'] as List).cast<Map<String, dynamic>>());
    final local = await store.readList('forecasts');
    if (result case Ok(:final value)) {
      final mine = {for (final e in local) e['date']: e};
      final onServer = {for (final e in value) e['date']};
      final merged = [
        for (final e in local)
          if (e['synced'] != true && !onServer.contains(e['date'])) e,
        for (final e in value)
          {...e, 'answer': e['answer'] ?? mine[e['date']]?['answer'], 'synced': true},
      ]..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
      await store.write('forecasts', merged);
      return merged.map(DayForecast.fromJson).toList();
    }
    return local.map(DayForecast.fromJson).toList();
  }

  Future<void> _pushCheckIns() async {
    await _pushForecasts();
    final waiting = {
      for (final f in await store.readList('forecasts'))
        if (f['synced'] != true) f['date'],
    };
    for (final e in await store.readList('checkins')) {
      if (e['synced'] == true || waiting.contains(e['date'])) continue;
      final result = await api.put<Object?>('/checkins/${e['date']}', e, (j) => j);
      if (result is! Ok) continue;
      final now = await store.readList('checkins');
      await store.write('checkins', [
        for (final x in now)
          // пока шёл запрос, человек мог поправить ответ: тогда отметку не ставим
          x.toString() == e.toString() ? {...x, 'synced': true} : x,
      ]);
    }
  }

  // новые сверху; без сети отдаём то, что есть на телефоне
  Future<List<CheckIn>> fetchCheckIns() async {
    await _pushCheckIns();
    final result = await api.get('/checkins',
        (j) => (j['items'] as List).map((e) => CheckIn.fromJson(e as Map<String, dynamic>)).toList());
    final local = await store.readList('checkins');
    if (result case Ok(:final value)) {
      final waiting = {
        for (final e in local)
          if (e['synced'] != true) e['date']: e,
      };
      final merged = [
        ...waiting.values,
        for (final c in value)
          if (!waiting.containsKey(isoDay(c.day))) {...c.toJson(), 'synced': true},
      ]..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
      await store.write('checkins', merged);
      return merged.map(CheckIn.fromJson).toList();
    }
    return local.map(CheckIn.fromJson).toList();
  }

  Future<Result<List<SportEvent>>> fetchEvents() => _cached(
      'events',
      '/sport-events',
      (j) => (j['items'] as List)
          .map((e) => SportEvent.fromJson(e as Map<String, dynamic>))
          .toList());

  // после добавления и удаления: иначе без сети план забудет о матче
  Future<void> cacheEvents(List<SportEvent> events) =>
      store.write('events', {'items': events.map((e) => e.toJson()).toList()});

  Future<Result<SportEvent>> addEvent(SportEvent e) => api.post(
      '/sport-events', e.toJson(), (j) => SportEvent.fromJson(j as Map<String, dynamic>));

  Future<Result<List<Measurement>>> fetchMeasurements() => _cached(
      'measurements',
      '/measurements',
      (j) => (j['items'] as List)
          .map((e) => Measurement.fromJson(e as Map<String, dynamic>))
          .toList());

  Future<Result<void>> saveMeasurement(Measurement m) =>
      api.put<void>('/measurements/${isoDay(m.day)}', m.toJson(), (_) {});

  Future<Result<void>> deleteMeasurement(DateTime day) =>
      api.delete('/measurements/${isoDay(day)}');

  Future<Result<void>> deleteEvent(int id) => api.delete('/sport-events/$id');
}
