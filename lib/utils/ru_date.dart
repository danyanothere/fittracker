// Работа с датами: день без времени, ISO для сервера, русский текст для экрана.
const ruMonths = [
  'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
  'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
];
const ruWeekdaysShort = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
const ruWeekdays = [
  'понедельник', 'вторник', 'среда', 'четверг', 'пятница', 'суббота', 'воскресенье',
];

String formatRuDate(DateTime d) => '${d.day} ${ruMonths[d.month - 1]} ${d.year}';
String formatRuShort(DateTime d) => '${d.day} ${ruMonths[d.month - 1]}';

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

// Сдвиг через конструктор, а не Duration: иначе перевод часов сбивает день.
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

// Сколько календарных дней от [from] до [to].
int daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;

DateTime mondayOf(DateTime d) => addDays(d, 1 - d.weekday);

String isoDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// "2026-10-23" или старые форматы "23 октября 2026" и "23.10.2026"; null, если не разобрать
DateTime? parseDay(String raw) {
  final text = raw.trim();
  final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
  if (iso != null) {
    return DateTime(int.parse(iso[1]!), int.parse(iso[2]!), int.parse(iso[3]!));
  }
  final dotted = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(text);
  if (dotted != null) {
    return DateTime(int.parse(dotted[3]!), int.parse(dotted[2]!), int.parse(dotted[1]!));
  }
  final parts = text.split(RegExp(r'\s+'));
  if (parts.length != 3) return null;
  final day = int.tryParse(parts[0]);
  final month = ruMonths.indexOf(parts[1]) + 1;
  final year = int.tryParse(parts[2]);
  if (day == null || month == 0 || year == null) return null;
  return DateTime(year, month, day);
}

// plural(3, 'день', 'дня', 'дней') -> "3 дня"
String plural(int n, String one, String few, String many) {
  final m10 = n % 10, m100 = n % 100;
  if (m10 == 1 && m100 != 11) return '$n $one';
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return '$n $few';
  return '$n $many';
}

// 40.0 -> "40", 42.5 -> "42.5"
String formatWeight(double w) =>
    w == w.roundToDouble() ? w.toStringAsFixed(0) : w.toStringAsFixed(1);
