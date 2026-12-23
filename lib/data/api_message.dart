import 'dart:convert';
import 'package:http/http.dart' as http;

// Вскрывает конверт ошибки {"error":{"code","message"}} и переводит code
// в русское сообщение для экрана. Английский message на экран не попадает.
String apiMessage(http.Response res) {
  try {
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final error = body['error'] as Map<String, dynamic>;
    switch (error['code'] as String) {
      case 'VALIDATION_ERROR':
        return 'Отправленные данные недействительны';
      case 'INVALID_EMAIL':
        return 'Такой почты не бывает, проверь адрес';
      case 'EMAIL_DOMAIN':
        return 'На этот адрес нельзя отправить письмо. Проверь часть после @';
      case 'WEAK_PASSWORD':
        return 'Пароль слишком простой, придумай другой';
      case 'UNAUTHORIZED':
        return 'Неверная почта или пароль';
      case 'EMAIL_TAKEN':
        return 'Аккаунт с этой почтой уже есть, войди в него';
      case 'BAD_CODE':
        return 'Код неверный или устарел. Запроси новый';
      case 'EXERCISE_EXISTS':
        return 'Упражнение с таким названием уже есть';
      case 'NOT_FOUND':
        return 'Запись не существует';
      default:
        return 'Ошибка сервера (${error['code']})';
    }
  } on FormatException {
    return 'Ошибка сервера (${res.statusCode})'; // тело вне контракта (HTML от прокси)
  } on TypeError {
    return 'Ошибка сервера (${res.statusCode})';
  }
}
