import 'result.dart';
import '../models/workout_session.dart';

// Список тренировок и то, откуда он взят.
typedef SessionList = ({List<WorkoutSession> items, bool fromCache});

// Контракт тренировок (CRUD).
abstract class SessionRepository {
  Future<Result<SessionList>> fetchAll();
  Future<Result<WorkoutSession>> create(WorkoutSession session);
  Future<Result<void>> delete(int id);
}
