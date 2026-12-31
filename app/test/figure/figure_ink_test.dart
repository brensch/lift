import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/figure/figure_ink.dart';

void main() {
  test('what lies over a muscle nobody can see is lit faintly', () {
    const shares = {'transversus_abdominis': 1.0};
    expect(figureHidden(shares), ['transversus_abdominis']);
    expect(figureShares(shares, null), {
      'transversus_abdominis': 1.0,
      'rectus_abdominis': 0.25,
      'external_oblique': 0.25,
    });
  });

  test('a hidden muscle beside one that shows changes nothing', () {
    const shares = {'subscapularis': 1.0, 'pectoralis_major_sternocostal': 1.0};
    expect(figureHidden(shares), isEmpty);
    expect(figureShares(shares, null), shares);
  });

  test('a helper that shows more keeps its own colour', () {
    const shares = {'subscapularis': 1.0, 'deltoid_anterior': 0.5};
    expect(figureHidden(shares), ['subscapularis']);
    expect(figureShares(shares, null)['deltoid_anterior'], 0.5);
  });

  test('nothing worked, nothing hidden', () {
    expect(figureHidden(const {}), isEmpty);
    expect(figureShares(const {}, null), isEmpty);
  });
}
