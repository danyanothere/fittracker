import 'package:flutter/foundation.dart';
import '../data/profile_repository.dart';
import '../data/result.dart';
import '../utils/ru_date.dart';
import 'forecast.dart';
import 'training_profile.dart';

// Анкета, самочувствие на сегодня и календарь матчей.
class ProfileModel extends ChangeNotifier {
  ProfileModel(this._repository);
  final ProfileRepository _repository;

  bool _loading = false;
  String? _error;
  Account? _account;
  List<CheckIn> _checkIns = const []; // новые сверху
  List<SportEvent> _events = const [];
  List<DayForecast> _forecasts = const []; // новые сверху

  bool get isLoading => _loading;
  String? get error => _error;
  Account? get account => _account;
  TrainingProfile? get profile => _account?.profile;
  // аккаунт из server/bin/demo.dart: в нём не человек, а модель
  bool get isDemo => _account?.email.endsWith('@fittrack.test') ?? false;
  CheckIn? get checkIn => _checkIns.firstOrNull;
  List<CheckIn> get checkIns => List.unmodifiable(_checkIns);
  List<DayForecast> get forecasts => List.unmodifiable(_forecasts);
  List<SportEvent> get events => List.unmodifiable(_events);

  // вошёл, но анкету ещё не заполнил
  bool get needsOnboarding => _account != null && _account!.profile == null;

  List<SportEvent> upcoming({DateTime? now}) =>
      _events.where((e) => daysBetween(now ?? DateTime.now(), e.day) >= 0).toList()
        ..sort((a, b) => a.day.compareTo(b.day));

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    switch (await _repository.fetchAccount()) {
      case Ok(:final value):
        _account = value;
        if (await _repository.fetchEvents() case Ok(:final value)) _events = value;
        _checkIns = await _repository.fetchCheckIns();
        _forecasts = await _repository.fetchForecasts();
      case Err(:final msg):
        _error = msg;
    }
    _loading = false;
    notifyListeners();
  }

  void clear() {
    _account = null;
    _checkIns = const [];
    _events = const [];
    _forecasts = const [];
    _error = null;
    notifyListeners();
  }

  Future<String?> saveProfile(TrainingProfile p) => _saved(_repository.saveProfile(p));

  Future<String?> saveAccount(String name, Uint8List? avatar) =>
      _saved(_repository.saveAccount(name, avatar));

  Future<String?> _saved(Future<Result<Account>> request) async {
    switch (await request) {
      case Ok(:final value):
        _account = value;
        notifyListeners();
        return null;
      case Err(:final msg):
        return msg;
    }
  }

  Future<void> saveForecast(DayForecast f) async {
    _forecasts = [
      f,
      for (final old in _forecasts)
        if (daysBetween(old.day, f.day) != 0) old,
    ];
    await _repository.saveForecast(f);
  }

  Future<void> saveCheckIn(CheckIn c) async {
    _forecasts = [
      for (final f in _forecasts) daysBetween(f.day, c.day) == 0 ? f.answered(c.sore) : f,
    ];
    _checkIns = [
      c,
      for (final old in _checkIns)
        if (daysBetween(old.day, c.day) != 0) old,
    ];
    notifyListeners(); // план пересчитывается сразу, отправка идёт следом
    await _repository.saveCheckIn(c);
  }

  Future<String?> addEvents(List<SportEvent> drafts) async {
    String? error;
    for (final d in drafts) {
      switch (await _repository.addEvent(d)) {
        case Ok(:final value):
          _events = [..._events, value]..sort((a, b) => a.day.compareTo(b.day));
        case Err(:final msg):
          error = msg;
      }
      if (error != null) break;
    }
    await _repository.cacheEvents(_events);
    notifyListeners();
    return error;
  }

  Future<String?> removeEvent(int id) async {
    switch (await _repository.deleteEvent(id)) {
      case Ok():
        _events = _events.where((e) => e.id != id).toList();
        await _repository.cacheEvents(_events);
        notifyListeners();
        return null;
      case Err(:final msg):
        return msg;
    }
  }
}
