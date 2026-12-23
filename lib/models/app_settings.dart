import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Настройки вида. Общие для телефона, поэтому не зависят от аккаунта.
class AppSettings extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.dark; // основная тема бренда
  bool patterns = false; // узоры на мышцах для тех, кто плохо различает цвета

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    themeMode = ThemeMode.values.asNameMap()[prefs.getString('theme')] ?? ThemeMode.dark;
    patterns = prefs.getBool('patterns') ?? false;
  }

  Future<void> setTheme(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setString('theme', mode.name);
  }

  Future<void> setPatterns(bool value) async {
    patterns = value;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool('patterns', value);
  }
}
