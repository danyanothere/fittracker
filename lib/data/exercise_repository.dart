import 'result.dart';
import '../models/exercise.dart';

// Контракт: ЧТО можно просить про упражнения.
abstract class ExerciseRepository {
  Future<Result<List<Exercise>>> fetchAll(
      {int page = 1, int limit = 20, String? search, String? group});

  // весь справочник сразу: нужен движку рекомендаций
  Future<Result<List<Exercise>>> fetchLibrary();

  Future<Result<Exercise>> create(Exercise draft);
  Future<Result<void>> delete(int id);
}
