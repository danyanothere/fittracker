import 'package:fit_track/domain/coach.dart';
import 'package:fit_track/domain/daily_planner.dart';
import 'package:flutter_test/flutter_test.dart';

DailyPlan _plan(List<String> focus, [List<PlanReason> reasons = const []]) => DailyPlan(
    day: DateTime(2026, 12, 23), type: PlanType.strength, title: 't',
    focus: focus, items: const [], reasons: reasons);

void main() {
  const fresh = {'Ноги': 1.0, 'Грудь': 1.0, 'Спина': 1.0, 'Плечи': 1.0, 'Руки': 1.0, 'Кор': 1.0};

  test('Макс называет мышцы дня и кто ещё отдыхает', () {
    expect(Coach.today(_plan(['Ноги', 'Грудь']), {...fresh, 'Спина': 0.6}),
        'Сегодня ноги и грудь. Спина ещё отдыхает.');
    expect(Coach.today(_plan(['Ноги']), {...fresh, 'Спина': 0.6, 'Руки': 0.7}),
        'Сегодня ноги. Спина и руки ещё отдыхают.');
    expect(Coach.today(_plan(['Ноги']), fresh), contains('восстановилось'));
  });

  test('про матч и самочувствие Макс говорит в первую очередь', () {
    const why = PlanReason(ReasonKind.sport, 'Завтра матч: не трогаем ноги');
    expect(Coach.today(_plan(['Грудь'], [why]), fresh), 'Завтра матч: не трогаем ноги.');
  });

  test('совет по готовности называет срок и не хвалит больную мышцу', () {
    expect(Coach.recovery({...fresh, 'Спина': 0.6}, const {}, (_) => 1),
        endsWith('Спине нужен отдых: готова завтра.'));
    final sore = Coach.recovery({...fresh, 'Спина': 0.6}, const {'Плечи'}, (_) => 2);
    expect(sore, isNot(contains('плечи и')));
    expect(sore, contains('Болит: плечи'));
    expect(Coach.readyIn('Ноги', 3), 'готовы через 3 дня');
    expect(Coach.readyIn('Кор', 7), 'готов через 7 дней');
    expect(Coach.recovery(fresh, const {}, (_) => 0), contains('любую мышцу'));
  });
}
