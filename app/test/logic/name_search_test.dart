import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/logic/name_search.dart';

void main() {
  test('a name is found however it is typed', () {
    for (final typed in [
      'muscle up',
      'Muscle-Up',
      'muscle-ups',
      'muscleup',
      'muscleups',
      'up muscle',
      'mus',
      ' ',
      '-',
    ]) {
      expect(nameMatches(typed, ['Muscle-Up']), isTrue, reason: typed);
    }
    expect(nameMatches('farmers', ["Farmer's Carry"]), isTrue);
    expect(nameMatches('press', ['Bench Press']), isTrue);
    expect(nameMatches('ohp', ['Overhead Press', 'OHP']), isTrue);
  });

  test('a name without one of the words is not', () {
    expect(nameMatches('muscle down', ['Muscle-Up']), isFalse);
    expect(nameMatches('hp', ['Bench Press']), isFalse);
    expect(nameMatches('bench row', ['Bench Press', 'Row']), isFalse);
  });
}
