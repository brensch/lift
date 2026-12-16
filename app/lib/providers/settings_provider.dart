import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../logic/user_profile.dart';
import '../logic/weight_units.dart';
import '../services/app_logger.dart';
import '../services/workout_service.dart';

class SettingsProvider extends ChangeNotifier {
  /// Settings are part of the account, on this phone.
  final WorkoutServiceWrapper _account;

  static Map<double, Color> defaultPlateColors([
    WeightUnit unit = WeightUnit.WEIGHT_UNIT_LB,
  ]) => isMetricUnit(unit)
      ? {
          25: Colors.red,
          20: Colors.blue,
          15: const Color(0xFFFFEB3B),
          10: Colors.green,
          5: const Color(0xFF616161),
          2.5: const Color(0xFFBDBDBD),
          1.25: const Color(0xFFE0E0E0),
        }
      : {
          45: Colors.red,
          35: Colors.blue,
          25: const Color(0xFFFFEB3B),
          10: Colors.green,
          5: const Color(0xFF616161),
          2.5: const Color(0xFFBDBDBD),
        };

  /// The colours the user recorded, keyed by plate (of whichever unit they
  /// chose them in).
  Map<double, Color> _chosenColors = {};
  Map<double, Color> _plateColors = defaultPlateColors();
  WeightUnit _weightUnit = WeightUnit.WEIGHT_UNIT_LB;

  /// What a lifetime's calories can be counted in, the default first, as
  /// the core lists them; and the one picked, by key.
  List<Food> _foods = const [];
  String _foodKey = '';

  SettingsProvider(this._account);

  Map<double, Color> get plateColors => _plateColors;
  WeightUnit get weightUnit => _weightUnit;
  List<Food> get foods => _foods;

  /// The food totals are counted in: the one picked, else the default
  /// (also for one a newer app picked that this one doesn't have). Burgers
  /// of 500 kcal before the settings are read.
  Food get food =>
      _foods.where((f) => f.key == _foodKey).firstOrNull ??
      _foods.firstOrNull ??
      Food(key: 'burger', kcal: 500);

  Color plateColor(double weight) {
    return _plateColors[weight] ?? Colors.purple;
  }

  /// Every plate of [unit]: the user's colour where they chose one, the
  /// unit's default otherwise.
  static Map<double, Color> _colorsFor(
    WeightUnit unit,
    Map<double, Color> chosen,
  ) => {
    for (final MapEntry(key: plate, value: fallback) in defaultPlateColors(
      unit,
    ).entries)
      plate: chosen[plate] ?? fallback,
  };

  /// Reads the settings from the account. If that fails, what is shown
  /// stays as it was.
  Future<void> load() async {
    final List<UserSetting> settings;
    final List<Food> foods;
    try {
      settings = await _account.getSettings();
      foods = await _account.listFoods();
    } catch (e) {
      AppLogger.instance.warn('Settings', 'load failed', {
        'error': e.toString(),
      });
      return;
    }
    var unit = WeightUnit.WEIGHT_UNIT_LB;
    var chosen = <double, Color>{};
    var food = '';
    for (final setting in settings) {
      switch (setting.whichSetting()) {
        case UserSetting_Setting.plateColors:
          chosen = _parsePlateColors(setting.plateColors);
        case UserSetting_Setting.weightUnit:
          unit = setting.weightUnit.unit;
        case UserSetting_Setting.foodUnit:
          food = setting.foodUnit.key;
        case UserSetting_Setting.notSet:
          break;
      }
    }
    _foods = foods;
    _foodKey = food;
    _weightUnit = unit;
    _chosenColors = chosen;
    _plateColors = _colorsFor(unit, chosen);
    notifyListeners();
  }

  void clear() {
    _weightUnit = WeightUnit.WEIGHT_UNIT_LB;
    _foodKey = '';
    _chosenColors = {};
    _plateColors = defaultPlateColors(_weightUnit);
    notifyListeners();
  }

  /// Shows [unit] without recording it (onboarding records it through
  /// CompleteOnboarding).
  void applyWeightUnitLocally(WeightUnit unit) {
    if (_weightUnit == unit) return;
    _weightUnit = unit;
    _plateColors = _colorsFor(unit, _chosenColors);
    notifyListeners();
  }

  Future<void> updateWeightUnit(WeightUnit unit) async {
    if (_weightUnit == unit) return;
    applyWeightUnitLocally(unit);

    try {
      await _account.updateSetting(
        UserSetting(weightUnit: WeightUnitConfig(unit: unit)),
      );
    } catch (e) {
      AppLogger.instance.warn('Settings', 'weight unit update failed', {
        'error': e.toString(),
      });
    }
  }

  /// Counts totals in the food [key] from now on (one of [foods]).
  Future<void> chooseFood(String key) async {
    if (food.key == key) return;
    _foodKey = key;
    notifyListeners();
    try {
      await _account.updateSetting(
        UserSetting(foodUnit: FoodUnitConfig(key: key)),
      );
    } catch (e) {
      AppLogger.instance.warn('Settings', 'food update failed', {
        'error': e.toString(),
      });
    }
  }

  /// Records [color] for [plate] alongside the user's other choices (of
  /// either unit); plates they never chose keep following the defaults.
  Future<void> choosePlateColor(double plate, Color color) async {
    _chosenColors = {..._chosenColors, plate: color};
    _plateColors = _colorsFor(_weightUnit, _chosenColors);
    notifyListeners();

    final config = PlateColorsConfig(
      plates: _chosenColors.entries
          .map((e) => PlateColor(weight: e.key, hexColor: colorHex(e.value)))
          .toList(),
    );

    try {
      await _account.updateSetting(UserSetting(plateColors: config));
    } catch (e) {
      AppLogger.instance.warn('Settings', 'plate colours update failed', {
        'error': e.toString(),
      });
    }
  }

  static Map<double, Color> _parsePlateColors(PlateColorsConfig config) => {
    for (final plate in config.plates)
      plate.weight: ?colorFromHex(plate.hexColor),
  };
}
