import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'token_store.dart';

// JSON-хранилище на телефоне. Ключи отдельные для каждого пользователя.
class LocalStore {
  LocalStore(this.tokens);
  final TokenStore tokens;

  Future<String> _key(String name) async => 'u${await tokens.userId()}_$name';

  Future<Object?> read(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(await _key(name));
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null; // битый кэш равен отсутствию кэша
    }
  }

  Future<List<Map<String, dynamic>>> readList(String name) async {
    final data = await read(name);
    return data is List ? data.cast<Map<String, dynamic>>() : [];
  }

  Future<void> write(String name, Object? value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(await _key(name), jsonEncode(value));
  }

  Future<void> remove(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(await _key(name));
  }
}
