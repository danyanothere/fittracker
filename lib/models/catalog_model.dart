import 'package:flutter/foundation.dart';
import '../data/result.dart';
import '../data/exercise_repository.dart';
import 'exercise.dart';

// Состояние каталога: триада loading/data/error + поиск и пагинация ломтями.
// library: весь справочник, по нему работают план дня, формы и детали.
class CatalogModel extends ChangeNotifier {
  CatalogModel(this._repository);
  final ExerciseRepository _repository;

  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  List<Exercise> _exercises = const [];
  List<Exercise> _library = const [];
  String _search = '';
  String _group = '';
  int _page = 1;
  bool _hasMore = false;
  int _request = 0; // номер последнего запроса: старый ответ не затирает новый
  static const _limit = 10;

  bool get isLoading => _loading;
  bool get isLoadingMore => _loadingMore;
  String? get error => _error;
  String get search => _search;
  String get group => _group;
  bool get hasMore => _hasMore;
  List<Exercise> get exercises => List.unmodifiable(_exercises);
  List<Exercise> get library => List.unmodifiable(_library);

  Exercise? byId(int id) {
    for (final e in _library.followedBy(_exercises)) {
      if (e.id == id) return e;
    }
    return null;
  }

  Future<void> loadLibrary() async {
    if (await _repository.fetchLibrary() case Ok(:final value)) {
      _library = value;
      notifyListeners();
    }
  }

  // null: получилось, иначе текст ошибки
  Future<String?> create(Exercise draft) async =>
      _afterChange(await _repository.create(draft));

  Future<String?> remove(int id) async => _afterChange(await _repository.delete(id));

  Future<String?> _afterChange(Result<Object?> result) async {
    if (result case Err(:final msg)) return msg;
    await Future.wait([loadLibrary(), load()]);
    return null;
  }

  Future<void> load({String? search, String? group}) async {
    final request = ++_request;
    _search = search ?? _search;
    _group = group ?? _group;
    _page = 1;
    _loading = true;
    _loadingMore = false;
    _error = null;
    notifyListeners();
    final result = await _repository.fetchAll(
        page: _page, limit: _limit, search: _search, group: _group);
    if (request != _request) return;
    switch (result) {
      case Ok(:final value):
        _exercises = value;
        _hasMore = value.length == _limit; // полная страница -> видимо, есть ещё
      case Err(:final msg):
        _error = msg;
    }
    _loading = false;
    notifyListeners();
  }

  // следующий ломоть. Вызывается из build-а хвоста списка, поэтому
  // _loadingMore ставится БЕЗ notifyListeners() (иначе setState во время build).
  Future<void> loadMore() async {
    if (_loadingMore || _loading || !_hasMore) return;
    final request = _request;
    _loadingMore = true;
    final result = await _repository.fetchAll(
        page: _page + 1, limit: _limit, search: _search, group: _group);
    if (request != _request) return;
    switch (result) {
      case Ok(:final value):
        _page += 1;
        _exercises = [..._exercises, ...value]; // страница приклеивается
        _hasMore = value.length == _limit;
      case Err():
        _hasMore = false;
    }
    _loadingMore = false;
    notifyListeners();
  }
}
