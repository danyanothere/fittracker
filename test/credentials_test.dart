import 'package:fit_track/utils/credentials.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ненастоящая почта не проходит', () {
    for (final bad in ['', 'a', 'a@', '@b.md', 'a@b', 'a@@b.md', 'a b@c.md', 'a..b@c.md',
        '.a@c.md', 'a@-c.md', 'a@c..md', 'a@c.m', 'вася@mail.ru', 'a@1.2']) {
      expect(emailProblem(bad), isNotNull, reason: bad);
    }
    for (final ok in ['a@b.md', 'Ion.Popa+gym@isa.utm.md', 'x_1@mail.ru', ' a@gmail.com ']) {
      expect(emailProblem(ok), isNull, reason: ok);
    }
  });

  test('опечатка в домене исправляется, настоящий домен не трогаем', () {
    expect(emailSuggestion('ion@gmial.com'), 'ion@gmail.com');
    expect(emailSuggestion('ion@mail.com'), isNull);
  });

  test('пароль: длина, буква и цифра', () {
    expect(passwordProblem('abc1234'), isNotNull);
    expect(passwordProblem('12345678'), isNotNull);
    expect(passwordProblem('abcdefgh'), isNotNull);
    expect(passwordProblem('пароль2026'), isNull);
  });
}
