import 'api_client.dart';
import 'result.dart';

// register/login по контракту; token при успехе уходит в TokenStore.
class AuthApi {
  AuthApi(this.api);
  final ApiClient api;

  Future<Result<void>> register(String email, String password, String name) =>
      _post('/auth/register', {'email': email, 'password': password, 'name': name});

  Future<Result<void>> login(String email, String password) =>
      _post('/auth/login', {'email': email, 'password': password});

  // сервер отвечает одинаково, есть такой аккаунт или нет
  Future<Result<void>> forgotPassword(String email) =>
      api.post<void>('/auth/forgot', {'email': email}, (_) {});

  Future<Result<void>> resetPassword(String email, String code, String password) =>
      _post('/auth/reset', {'email': email, 'code': code, 'password': password});

  Future<void> logout() => api.tokens.clear();

  Future<Result<void>> _post(String path, Map<String, Object?> body) async {
    final result = await api.post(path, body, (j) => j['token'] as String);
    switch (result) {
      case Ok(:final value):
        await api.tokens.save(value);
        return const Ok(null);
      case Err(:final msg, :final offline):
        return Err(msg, offline: offline);
    }
  }
}
