import '../gen/workout/v1/settings.pb.dart';

const double poundsPerKilogram = 2.2046226218;
const double kilogramsPerPound = 0.45359237;

double poundsToKilograms(double pounds) => pounds * kilogramsPerPound;
double kilogramsToPounds(double kilograms) => kilograms * poundsPerKilogram;

bool isMetricUnit(WeightUnit unit) => unit == WeightUnit.WEIGHT_UNIT_KG;

String weightUnitSuffix(WeightUnit unit) => isMetricUnit(unit) ? 'kg' : 'lb';

double displayWeightFromPounds(double pounds, WeightUnit unit) =>
    isMetricUnit(unit) ? poundsToKilograms(pounds) : pounds;

double poundsFromDisplayWeight(double value, WeightUnit unit) =>
    isMetricUnit(unit) ? kilogramsToPounds(value) : value;

/// A weight's digits: two decimals where it has exactly two (someone typed
/// 187.25), else one. A stored weight is a float32, a hair off what was typed.
String _shown(double weight) {
  final hundredths = (weight * 100).roundToDouble() / 100;
  if ((weight - hundredths).abs() < 5e-5) return plateLabel(hundredths);
  return plateLabel(double.parse(weight.toStringAsFixed(1)));
}

String formatWeight(
  double pounds,
  WeightUnit unit, {
  bool includeUnit = false,
}) {
  final rounded = _shown(displayWeightFromPounds(pounds, unit));
  if (!includeUnit) return rounded;
  return '$rounded ${weightUnitSuffix(unit)}';
}

/// How a lift is held, for the weight picker: a dumbbell lift's weight is
/// always one dumbbell's, so a pair weighs twice it.
enum Dumbbells {
  /// Not a dumbbell lift.
  none,

  /// One dumbbell (a goblet squat, a one-arm row).
  one,

  /// A pair: the weight is each dumbbell's.
  pair,
}

/// A plate or bar as its weight is printed on it: "20", "2.5".
String plateLabel(double weight) =>
    weight % 1 == 0 ? '${weight.toInt()}' : '$weight';

/// What a barbell weighs until the person says (`SettingsProvider.barWeight`).
double standardBarWeight(WeightUnit unit) => isMetricUnit(unit) ? 20 : 45;

List<double> standardPlates(WeightUnit unit) => isMetricUnit(unit)
    ? const [25, 20, 15, 10, 5, 2.5, 1.25]
    : const [45, 35, 25, 10, 5, 2.5, 1.25];

/// A total lifted, short ([compactNumber]), in the user's unit, from
/// stored pounds.
String compactVolume(double pounds, WeightUnit unit) =>
    compactNumber(displayWeightFromPounds(pounds, unit));

/// A number, short: "940", "1.5k", "12k", "1.2M".
String compactNumber(double v) {
  if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
  if (v >= 1000) return '${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1)}k';
  return v.round().toString();
}

/// A weight as typed: "62.5", or "62,5" from a decimal-comma keypad. Null
/// when blank or not a number.
double? parseDisplayWeight(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

/// A body weight, from kg, in the unit the user picked: "81.2 kg",
/// "179.0 lb".
String bodyWeightText(double kg, WeightUnit unit) {
  final value = isMetricUnit(unit) ? kg : kilogramsToPounds(kg);
  return '${value.toStringAsFixed(1)} ${weightUnitSuffix(unit)}';
}
