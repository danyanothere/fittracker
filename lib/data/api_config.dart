import 'package:flutter/foundation.dart';

// База API. Эмулятор Android видит ноутбук как 10.0.2.2, а не localhost.
// Для телефона адрес задаётся при сборке:
//   flutter run --dart-define=API_BASE=http://192.168.1.10:8080
// В браузере сайт и API отдаёт один сервер, адрес берём из строки браузера.
const _base = String.fromEnvironment('API_BASE');
final apiBase = _base.isNotEmpty
    ? _base
    : kIsWeb
        ? Uri.base.origin
        : 'http://10.0.2.2:8080';
