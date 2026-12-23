import 'data/reminders.dart';
import 'models/catalog_model.dart';
import 'models/diary_model.dart';
import 'models/profile_model.dart';
import 'models/today_model.dart';
import 'models/workout_model.dart';
import 'utils/ru_date.dart';

// Загружает данные после входа и убирает их при выходе, чтобы следующий
// пользователь этого телефона не увидел чужой дневник.
class AppLoader {
  AppLoader({
    required this.catalog,
    required this.diary,
    required this.profile,
    required this.today,
    required this.workout,
    required this.reminders,
  }) {
    today.addListener(_reschedule);
    reminders.addListener(_reschedule);
  }

  final CatalogModel catalog;
  final DiaryModel diary;
  final ProfileModel profile;
  final TodayModel today;
  final WorkoutModel workout;
  final Reminders reminders;
  DateTime? _loadedDay;

  void _reschedule() =>
      reminders.schedule(today.week, skipToday: today.doneToday != null);

  Future<void> enter() async {
    _loadedDay = dayOf(DateTime.now());
    await Future.wait([
      today.restore(),
      workout.restore(),
      profile.load(),
      diary.load(),
      catalog.loadLibrary(),
      catalog.load(search: '', group: ''),
    ]);
  }

  // приложение вернулось на экран: новый день или была работа без сети
  Future<void> resume() async {
    final newDay = _loadedDay != null && daysBetween(_loadedDay!, DateTime.now()) != 0;
    if (newDay || diary.isOffline) {
      _loadedDay = dayOf(DateTime.now());
      await Future.wait([today.restore(), profile.load(), diary.load()]);
    }
  }

  void leave() {
    _loadedDay = null;
    diary.clear();
    profile.clear();
    reminders.cancelAll();
  }
}
