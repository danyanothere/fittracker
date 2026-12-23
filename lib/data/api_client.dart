import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'result.dart';
import 'token_store.dart';
import 'api_message.dart';

// Все запросы к серверу идут через этот класс: заголовки, таймаут и три слоя
// отказа (сеть, статус, формат ответа) описаны один раз, а не в каждом репозитории.
class ApiClient {
  ApiClient(this.baseUrl, this.tokens, {http.Client? client, this.onUnauthorized})
      : _http = client ?? http.Client();

  final String baseUrl;
  final TokenStore tokens;
  final void Function()? onUnauthorized; // решает корень: назад на login
  final http.Client _http;
  static const _timeout = Duration(seconds: 8);

  Future<Result<T>> get<T>(String path, T Function(dynamic json) parse,
          {Map<String, String>? query}) =>
      _send('GET', path, parse, query: query);

  Future<Result<T>> post<T>(String path, Object body, T Function(dynamic json) parse) =>
      _send('POST', path, parse, body: body);

  Future<Result<T>> put<T>(String path, Object body, T Function(dynamic json) parse) =>
      _send('PUT', path, parse, body: body);

  Future<Result<void>> delete(String path) => _send<void>('DELETE', path, (_) {});

  Future<Result<T>> _send<T>(String method, String path, T Function(dynamic json) parse,
      {Map<String, String>? query, Object? body}) async {
    try {
      final request =
          http.Request(method, Uri.parse('$baseUrl$path').replace(queryParameters: query));
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      final token = await tokens.read();
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      if (body != null) request.body = jsonEncode(body);

      final res =
          await http.Response.fromStream(await _http.send(request).timeout(_timeout))
              .timeout(_timeout);
      // 401 с token-ом = пропуск умер; без token-а это неверный пароль на входе
      if (res.statusCode == 401 && token != null) {
        await tokens.clear();
        onUnauthorized?.call();
        return Err<T>('Сессия истекла, войдите снова');
      }
      if (res.statusCode < 200 || res.statusCode > 299) return Err<T>(apiMessage(res));
      // тело читаем как UTF-8 сами: сервер не всегда указывает charset
      final json = res.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
      return Ok<T>(parse(json));
    } on SocketException {
      return Err<T>('Нет связи с сервером', offline: true);
    } on http.ClientException {
      return Err<T>('Нет связи с сервером', offline: true);
    } on TimeoutException {
      return Err<T>('Сервер не отвечает', offline: true);
    } on FormatException {
      return Err<T>('Сервер прислал непонятный ответ');
    } on TypeError {
      return Err<T>('Сервер прислал непонятный ответ');
    }
  }
}
