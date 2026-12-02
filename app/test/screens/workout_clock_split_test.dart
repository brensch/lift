import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/screens/workout/workout_clock_page.dart';

void main() {
  test('whole percents add up to 100', () {
    for (final seconds in [
      [1, 1, 1],
      [600, 1, 5],
      [3599, 7201, 13],
      [0, 10, 0],
    ]) {
      final p = wholePercents(seconds);
      expect(p.fold(0, (a, b) => a + b), 100, reason: '$seconds');
    }
    expect(wholePercents([1, 1, 1]), [34, 33, 33]);
  });

  test('a small part keeps room for its words and nothing overlaps', () {
    final widths = labelWidths([98, 1, 1], [60, 60, 60], 360);
    expect(widths.fold(0.0, (a, b) => a + b), closeTo(360, 0.1));
    for (final w in widths) {
      expect(w, greaterThanOrEqualTo(60 - 0.01));
    }
    // Room to spare: each its share.
    final roomy = labelWidths([50, 50], [10, 10], 200);
    expect(roomy, [100, 100]);
    // Not even the words fit: shared by need, still no more than the row.
    final tight = labelWidths([1, 1, 1], [200, 200, 200], 300);
    expect(tight.fold(0.0, (a, b) => a + b), closeTo(300, 0.1));
  });
}
