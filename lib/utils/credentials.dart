// Проверка почты и пароля до отправки. Сервер повторяет её и дополнительно
// узнаёт через DNS, принимает ли домен письма.
final _email = RegExp(
    r"^[a-z0-9!#$%&'*+/=?^_`{|}~-]+(\.[a-z0-9!#$%&'*+/=?^_`{|}~-]+)*"
    r'@([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]*[a-z0-9]$');

String? emailProblem(String? raw) {
  final v = (raw ?? '').trim().toLowerCase();
  if (v.isEmpty) return 'Введи почту';
  if (v.contains(RegExp('[а-яё]'))) return 'В почте русские буквы, смени раскладку';
  if (v.contains(' ')) return 'В почте не бывает пробелов';
  if (!v.contains('@')) return 'Не хватает знака @';
  if (!v.split('@').last.contains('.')) return 'Допиши адрес после @, например gmail.com';
  if (v.length > 254 || v.indexOf('@') > 64 || !_email.hasMatch(v)) {
    return 'Такой почты не бывает, проверь адрес';
  }
  return null;
}

const _typos = {
  'gmial.com': 'gmail.com', 'gmai.com': 'gmail.com', 'gmal.com': 'gmail.com',
  'gamil.com': 'gmail.com', 'gmaill.com': 'gmail.com', 'gmail.co': 'gmail.com',
  'gmail.con': 'gmail.com', 'gmail.cm': 'gmail.com', 'gmail.ru': 'gmail.com',
  'gmail.md': 'gmail.com', 'mail.ry': 'mail.ru', 'mail.r': 'mail.ru', 'maill.ru': 'mail.ru',
  'yandex.r': 'yandex.ru', 'yndex.ru': 'yandex.ru', 'yadnex.ru': 'yandex.ru',
  'outlok.com': 'outlook.com', 'outlook.con': 'outlook.com', 'hotmial.com': 'hotmail.com',
  'iclod.com': 'icloud.com', 'icloud.con': 'icloud.com', 'yahoo.con': 'yahoo.com',
};

// исправленный адрес, если домен похож на опечатку
String? emailSuggestion(String raw) {
  final v = raw.trim().toLowerCase();
  final at = v.lastIndexOf('@');
  if (at < 1) return null;
  final fixed = _typos[v.substring(at + 1)];
  return fixed == null ? null : '${v.substring(0, at + 1)}$fixed';
}

const minPassword = 8;

bool hasLetter(String v) => v.contains(RegExp(r'\p{L}', unicode: true));
bool hasDigit(String v) => v.contains(RegExp(r'\d'));

String? passwordProblem(String? raw) {
  final v = raw ?? '';
  if (v.isEmpty) return 'Придумай пароль';
  if (v.length < minPassword) return 'Минимум $minPassword символов, сейчас ${v.length}';
  if (v.length > 128) return 'Слишком длинный пароль';
  if (v.trim() != v) return 'Пробел в начале или в конце пароля';
  if (!hasLetter(v)) return 'Добавь хотя бы одну букву';
  if (!hasDigit(v)) return 'Добавь хотя бы одну цифру';
  return null;
}
