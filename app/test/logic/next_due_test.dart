/// When the next workout is due, as Home says it: a day, never a time.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/logic/next_due.dart';

void main() {
  int at(DateTime d) => d.millisecondsSinceEpoch;

  test('a due time in the night is the next day', () {
    expect(dueDay(at(DateTime(2026, 12, 8, 23, 30))), DateTime(2026, 12, 9));
    expect(dueDay(at(DateTime(2026, 12, 8, 3))), DateTime(2026, 12, 8));
    expect(dueDay(at(DateTime(2026, 12, 8, 14, 5))), DateTime(2026, 12, 8));
  });

  test('the reminder rings at 7am on the day', () {
    expect(reminderAt(at(DateTime(2026, 12, 9, 15))), DateTime(2026, 12, 9, 7));
    expect(reminderAt(at(DateTime(2026, 12, 8, 22))), DateTime(2026, 12, 9, 7));
  });

  test('due now, tomorrow, a weekday or a date: never a time', () {
    // Tuesday 8 December 2026, 10am.
    final now = DateTime(2026, 12, 8, 10);
    expect(dueLabel(0, now), 'Due now');
    expect(dueLabel(at(DateTime(2026, 12, 8, 9)), now), 'Due now');
    // Later today is today: due now.
    expect(dueLabel(at(DateTime(2026, 12, 8, 15)), now), 'Due now');
    // Past 9pm: the day after.
    expect(dueLabel(at(DateTime(2026, 12, 8, 22)), now), 'Tomorrow');
    expect(dueLabel(at(DateTime(2026, 12, 9, 18)), now), 'Tomorrow');
    expect(dueLabel(at(DateTime(2026, 12, 10, 2)), now), 'Thu');
    expect(dueLabel(at(DateTime(2026, 12, 18, 9)), now), 'Dec 18');
  });
}
