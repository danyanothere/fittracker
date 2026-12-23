// Запускать и в браузере: flutter test --platform chrome test/web_test.dart
// Числа там устроены иначе, и сохранение тренировки однажды ломалось только в нём.
import 'dart:convert';
import 'package:fit_track/data/api_client.dart';
import 'package:fit_track/data/http_session_repository.dart';
import 'package:fit_track/data/local_store.dart';
import 'package:fit_track/data/result.dart';
import 'package:fit_track/data/session_repository.dart';
import 'package:fit_track/data/token_store.dart';
import 'package:fit_track/models/diary_model.dart';
import 'package:fit_track/models/workout_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Broken implements SessionRepository {
  @override
  Future<Result<WorkoutSession>> create(WorkoutSession session) => throw RangeError('сбой');
  @override
  Future<Result<void>> delete(int id) => throw UnimplementedError();
  @override
  Future<Result<SessionList>> fetchAll() => throw UnimplementedError();
}

void main() {
  final draft = WorkoutSession(
      id: 0, day: DateTime(2026, 12, 23), durationMin: 5, source: 'daily',
      exercises: const ['Планка']);

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('тренировка сохраняется с сетью и без неё, номера не повторяются', () async {
    var online = true;
    final ids = <String>{};
    final tokens = TokenStore();
    final diary = DiaryModel(HttpSessionRepository(
      ApiClient('http://test', tokens, client: MockClient((r) async {
        if (!online) throw http.ClientException('нет сети');
        final body = jsonDecode(r.body) as Map<String, dynamic>;
        ids.add(body['clientId'] as String);
        return http.Response(jsonEncode({...body, 'id': ids.length}), 201,
            headers: {'content-type': 'application/json; charset=utf-8'});
      })),
      LocalStore(tokens),
    ));
    expect(await diary.add(draft), isA<Ok<WorkoutSession>>());
    expect(await diary.add(draft), isA<Ok<WorkoutSession>>());
    expect(ids, hasLength(2));
    expect(ids.first, hasLength(32));

    online = false;
    expect(await diary.add(draft), isA<Ok<WorkoutSession>>());
    expect(diary.pendingCount, 1);
    expect(diary.count, 3);
  });

  test('неожиданный сбой возвращает ошибку, а не вечное «Сохраняем»', () async {
    final diary = DiaryModel(_Broken());
    expect(await diary.add(draft), isA<Err<WorkoutSession>>());
    expect(diary.count, 0);
  });
}
