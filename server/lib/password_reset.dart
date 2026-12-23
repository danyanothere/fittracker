// Восстановление пароля: код из 6 цифр на почту, действует 15 минут.
//
// Письмо уходит через SMTP, если заданы переменные SMTP_HOST, SMTP_USER и
// SMTP_PASS (SMTP_PORT по умолчанию 587). Без них код печатается в консоль
// сервера: так удобно проверять на своём компьютере.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'package:shelf/shelf.dart';

import 'auth.dart';
import 'credentials.dart';
import 'db.dart';
import 'errors.dart';

const _lifetime = Duration(minutes: 15);
const _pause = Duration(minutes: 1); // между письмами
const _maxAttempts = 5;

String _hash(int userId, String code) =>
    Hmac(sha256, utf8.encode(jwtSecret)).convert(utf8.encode('$userId:$code')).toString();

int _now() => DateTime.now().millisecondsSinceEpoch;

/// POST /auth/forgot {email} -> всегда 200: чужой не узнает, есть ли такой аккаунт
Future<Response> forgotPassword(Request request) async {
  final body = await readJsonBody(request);
  final email = normalizeEmail(body == null ? '' : stringField(body, 'email') ?? '');
  if (!isEmailShape(email)) {
    return apiError(400, 'INVALID_EMAIL', 'A valid email is required');
  }
  final ok = jsonResponse({'status': 'sent'});
  final users = db.select('SELECT id FROM users WHERE lower(email) = ?', [email]);
  if (users.isEmpty) return ok;
  final userId = users.first['id'] as int;

  final old = db.select('SELECT sent_at FROM password_resets WHERE user_id = ?', [userId]);
  if (old.isNotEmpty && _now() - (old.first['sent_at'] as int) < _pause.inMilliseconds) {
    return ok; // письмо только что ушло
  }
  final code = Random.secure().nextInt(1000000).toString().padLeft(6, '0');
  db.execute(
    'INSERT OR REPLACE INTO password_resets (user_id, code_hash, sent_at, attempts) '
    'VALUES (?, ?, ?, 0)',
    [userId, _hash(userId, code), _now()],
  );
  _send(email, code); // без await: время ответа не выдаёт, есть ли аккаунт
  return ok;
}

/// POST /auth/reset {email, code, password} -> 200 {token} | 400
Future<Response> resetPassword(Request request) async {
  final body = await readJsonBody(request);
  final email = normalizeEmail(body == null ? '' : stringField(body, 'email') ?? '');
  final code = body == null ? '' : stringField(body, 'code') ?? '';
  final password = body == null ? '' : stringField(body, 'password') ?? '';
  final badCode = apiError(400, 'BAD_CODE', 'The code is wrong or expired');

  final rows = db.select(
    'SELECT r.* FROM password_resets r JOIN users u ON u.id = r.user_id '
    'WHERE lower(u.email) = ?',
    [email],
  );
  if (rows.isEmpty) return badCode;
  final r = rows.first;
  final userId = r['user_id'] as int;
  if (_now() - (r['sent_at'] as int) > _lifetime.inMilliseconds ||
      (r['attempts'] as int) >= _maxAttempts) {
    return badCode;
  }
  if (_hash(userId, code) != r['code_hash']) {
    db.execute('UPDATE password_resets SET attempts = attempts + 1 WHERE user_id = ?', [userId]);
    return badCode;
  }
  final problem = passwordProblem(password, email);
  if (problem != null) return apiError(400, 'WEAK_PASSWORD', problem);

  // старые входы на других телефонах перестают действовать
  db.execute('UPDATE users SET password_hash = ?, valid_from = ? WHERE id = ?',
      [hashPassword(password), _now() ~/ 1000, userId]);
  db.execute('DELETE FROM password_resets WHERE user_id = ?', [userId]);
  return jsonResponse({'token': issueToken(userId)});
}

Future<void> _send(String email, String code) async {
  final env = Platform.environment;
  final host = env['SMTP_HOST'], user = env['SMTP_USER'], pass = env['SMTP_PASS'];
  if (host == null || user == null || pass == null) {
    print('Код для восстановления пароля $email: $code');
    return;
  }
  final message = Message()
    ..from = Address(env['SMTP_FROM'] ?? user, 'FitTrack')
    ..recipients.add(email)
    ..subject = 'Код FitTrack: $code'
    ..text = 'Код для нового пароля: $code\nОн действует 15 минут.\n\n'
        'Если ты не просил код, ничего не делай: пароль останется прежним.';
  try {
    await send(
        message,
        SmtpServer(host,
            port: int.tryParse(env['SMTP_PORT'] ?? '') ?? 587, username: user, password: pass));
  } catch (e) {
    print('Письмо не отправлено: ${e.runtimeType}');
  }
}
