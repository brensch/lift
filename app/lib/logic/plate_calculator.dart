import '../gen/workout/v1/settings.pb.dart';
import 'weight_units.dart';

// Weights stored in pounds come back to kg a hair under the real weight;
// a plate counts if it fits within this.
const _plateSlack = 1e-3;

List<double> calcPlatesPerSide(double totalWeight, WeightUnit unit) {
  final barWeight = standardBarWeight(unit);
  final availablePlates = standardPlates(unit);
  if (totalWeight <= barWeight + _plateSlack) return [];

  double remaining = (totalWeight - barWeight) / 2;
  final plates = <double>[];

  for (final plate in availablePlates) {
    while (remaining >= plate - _plateSlack) {
      plates.add(plate);
      remaining -= plate;
    }
  }

  return plates;
}

/// A barbell lighter than the bar is a fixed barbell, its ends solid: 10,
/// 15 … 40 lb, 5, 7.5 … 17.5 kg. [weight] is in [unit].
bool isFixedBar(double weight, WeightUnit unit) =>
    weight > _plateSlack && weight < standardBarWeight(unit) - _plateSlack;

/// The lightest fixed barbell in [unit]: 10 lb, 5 kg.
double lightestFixedBar(WeightUnit unit) => isMetricUnit(unit) ? 5 : 10;

/// How far [weight] (in [unit]) is from the lightest fixed barbell to the
/// heaviest (40 lb, 17.5 kg): 0 to 1, how big its ends are drawn.
double fixedBarSize(double weight, WeightUnit unit) {
  final heaviest = isMetricUnit(unit) ? 17.5 : 40.0;
  return (weight / heaviest).clamp(0.0, 1.0);
}
