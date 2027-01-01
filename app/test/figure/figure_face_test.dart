import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/figure/figure_face.dart';

void main() {
  testWidgets('an emoji keeps its proportions', (tester) async {
    // The tests' own letters are solid squares: two of them are twice as wide
    // as they are high, and stay so.
    final pixels = (await tester.runAsync(() => emojiPicture('MM')))!;
    bool inked(int x, int y) =>
        pixels.getUint8(4 * (y * emojiSize + x) + 3) > 128;
    const middle = emojiSize ~/ 2;
    final all = [for (var i = 0; i < emojiSize; i++) i];
    expect(all.where((x) => inked(x, middle)).length, closeTo(emojiSize, 3));
    expect(all.where((y) => inked(middle, y)).length, closeTo(middle, 3));
  });
}
