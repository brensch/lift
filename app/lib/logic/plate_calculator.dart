import 'dart:math';

import '../gen/workout/v1/settings.pb.dart';
import 'weight_units.dart';

// Weights stored in pounds come back to kg a hair under the real weight;
// a plate counts if it fits within this.
const _plateSlack = 1e-3;

/// The plates each side of a bar weighing [bar] for [totalWeight], heaviest
/// first. All in [unit].
List<double> calcPlatesPerSide(
  double totalWeight,
  WeightUnit unit, {
  required double bar,
}) {
  final availablePlates = standardPlates(unit);
  if (totalWeight <= bar + _plateSlack) return [];

  double remaining = (totalWeight - bar) / 2;
  final plates = <double>[];

  for (final plate in availablePlates) {
    while (remaining >= plate - _plateSlack) {
      plates.add(plate);
      remaining -= plate;
    }
  }

  return plates;
}

/// What the plates each side leave out of [totalWeight], for each side: a
/// weight typed in that no plates make. 0 when they make it, and for a
/// fixed barbell, which has none. To two decimals, all in [unit].
double plateRemainder(
  double totalWeight,
  WeightUnit unit, {
  required double bar,
}) {
  if (totalWeight <= bar + _plateSlack) return 0;
  final loaded = calcPlatesPerSide(
    totalWeight,
    unit,
    bar: bar,
  ).fold(0.0, (sum, plate) => sum + plate);
  final left = (totalWeight - bar) / 2 - loaded;
  return max(0, (left * 100).round() / 100);
}

/// A barbell lighter than the bar is a fixed barbell, its ends solid: 10,
/// 15 … 40 lb, 5, 7.5 … 17.5 kg. [weight] and [bar] are in one unit.
bool isFixedBar(double weight, {required double bar}) =>
    weight > _plateSlack && weight < bar - _plateSlack;

/// The lightest fixed barbell in [unit]: 10 lb, 5 kg.
double lightestFixedBar(WeightUnit unit) => isMetricUnit(unit) ? 5 : 10;

/// The step fixed barbells come in, in [unit]: 5 lb, 2.5 kg.
double _fixedBarStep(WeightUnit unit) => isMetricUnit(unit) ? 2.5 : 5;

/// The nearest barbell weight to [weight] on a bar weighing [bar], as the
/// core's `snap_barbell`: from the bar up in [step]s, under it a fixed
/// barbell. All in [unit].
double snapBarbell(
  double weight,
  WeightUnit unit, {
  required double bar,
  required double step,
}) {
  if (weight >= bar) return bar + ((weight - bar) / step).round() * step;
  final fixedStep = _fixedBarStep(unit);
  final fixed = max(
    (weight / fixedStep).round() * fixedStep,
    lightestFixedBar(unit),
  );
  return min(fixed, bar);
}

/// How far [weight] (in [unit]) is from the lightest fixed barbell to the
/// heaviest (40 lb, 17.5 kg): 0 to 1, how big its ends are drawn.
double fixedBarSize(double weight, WeightUnit unit) {
  final heaviest = isMetricUnit(unit) ? 17.5 : 40.0;
  return (weight / heaviest).clamp(0.0, 1.0);
}
