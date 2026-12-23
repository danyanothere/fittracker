// База API. Эмулятор Android видит ноутбук как 10.0.2.2, а не localhost.
// Для телефона адрес задаётся при сборке:
//   flutter run --dart-define=API_BASE=http://192.168.1.10:8080
const apiBase = String.fromEnvironment('API_BASE', defaultValue: 'http://10.0.2.2:8080');
