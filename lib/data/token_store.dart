import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

// Пропуск (JWT-token) поверх shared_preferences. Пароль локально не хранится.
class TokenStore {
  static const _key = 'auth_token';

  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(_key); // null: не вошёл

  Future<void> save(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, token); // login -> setString
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key); // logout и 401: мёртвый пропуск выбрасывают
  }

  // чей это token: поле sub внутри JWT. Нужен, чтобы не смешать данные двух аккаунтов
  Future<String> userId() async {
    final token = await read();
    if (token == null) return 'guest';
    try {
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1])));
      return (jsonDecode(payload) as Map<String, dynamic>)['sub'] as String;
    } catch (_) {
      return 'guest';
    }
  }
}
