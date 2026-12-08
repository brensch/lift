/// When the next workout is due, as Home says it: never in the night, and
/// in words by how far off it is.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/logic/next_due.dart';

void main() {
  test('a time in the night waits for 7am', () {
    expect(awake(DateTime(2026, 12, 8, 23, 30)), DateTime(2026, 12, 9, 7));
    expect(awake(DateTime(2026, 12, 8, 3)), DateTime(2026, 12, 8, 7));
    expect(awake(DateTime(2026, 12, 8, 14, 5)), DateTime(2026, 12, 8, 14, 5));
    expect(awake(DateTime(2026, 12, 8, 21)), DateTime(2026, 12, 9, 7));
  });

  test('the clock in few letters', () {
    expect(clock(DateTime(2026, 1, 1, 7)), '7am');
    expect(clock(DateTime(2026, 1, 1, 15, 30)), '3:30pm');
    expect(clock(DateTime(2026, 1, 1, 0, 5)), '12:05am');
    expect(clock(DateTime(2026, 1, 1, 12)), '12pm');
  });

  test('due now, today, tomorrow, a weekday or a date', () {
    // Tuesday 8 December 2026, 10am.
    final now = DateTime(2026, 12, 8, 10);
    int at(DateTime d) => d.millisecondsSinceEpoch;
    expect(dueLabel(0, now), 'Due now');
    expect(dueLabel(at(DateTime(2026, 12, 8, 9)), now), 'Due now');
    expect(dueLabel(at(DateTime(2026, 12, 8, 15)), now), 'Today, 3pm');
    // Past 9pm: the morning after.
    expect(dueLabel(at(DateTime(2026, 12, 8, 22)), now), 'Tomorrow, 7am');
    expect(dueLabel(at(DateTime(2026, 12, 10, 2)), now), 'Thu, 7am');
    expect(dueLabel(at(DateTime(2026, 12, 18, 9)), now), 'Dec 18, 9am');
  });
}
