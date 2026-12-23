import 'api_client.dart';
import 'exercise_repository.dart';
import 'local_store.dart';
import 'result.dart';
import '../models/exercise.dart';

// Справочник с сервера. Последняя полная копия лежит на телефоне:
// без сети каталог, поиск и подбор тренировки продолжают работать.
class HttpExerciseRepository implements ExerciseRepository {
  HttpExerciseRepository(this.api, this.store);
  final ApiClient api;
  final LocalStore store;
  static const _cache = 'exercises';

  static List<Exercise> _items(dynamic j) => (j['items'] as List)
      .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
      .toList();

  @override
  Future<Result<List<Exercise>>> fetchAll(
      {int page = 1, int limit = 20, String? search, String? group}) async {
    final result = await api.get('/exercises', _items, query: {
      'page': '$page',
      'limit': '$limit',
      if (search != null && search.isNotEmpty) 'search': search,
      if (group != null && group.isNotEmpty) 'group': group,
    });
    if (result case Err(offline: true)) {
      final saved = await _cached();
      if (saved.isEmpty) return result;
      final q = (search ?? '').trim().toLowerCase();
      final found = saved.where((e) =>
          (group == null || group.isEmpty || e.muscleGroup == group) &&
          (e.name.toLowerCase().contains(q) || e.muscleGroup.toLowerCase().contains(q)));
      return Ok(found.skip((page - 1) * limit).take(limit).toList());
    }
    return result;
  }

  @override
  Future<Result<List<Exercise>>> fetchLibrary() async {
    final all = <Exercise>[];
    for (var page = 1;; page++) {
      final result = await api.get('/exercises', _items, query: {'page': '$page', 'limit': '100'});
      switch (result) {
        case Ok(:final value):
          all.addAll(value);
          if (value.length < 100) {
            await store.write(_cache, all.map((e) => e.toJson()).toList());
            return Ok(all);
          }
        case Err(:final offline):
          final saved = offline ? await _cached() : const <Exercise>[];
          return saved.isEmpty ? result : Ok(saved);
      }
    }
  }

  @override
  Future<Result<Exercise>> create(Exercise draft) => api.post(
      '/exercises', draft.toJson(), (j) => Exercise.fromJson(j as Map<String, dynamic>));

  @override
  Future<Result<void>> delete(int id) => api.delete('/exercises/$id');

  Future<List<Exercise>> _cached() async =>
      (await store.readList(_cache)).map(Exercise.fromJson).toList();
}
