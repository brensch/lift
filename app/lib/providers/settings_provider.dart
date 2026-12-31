import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
          1.25: const Color(0xFFE0E0E0),
        };

  /// The colours the user recorded, keyed by plate (of whichever unit they
  /// chose them in).
  Map<double, Color> _chosenColors = {};
  Map<double, Color> _plateColors = defaultPlateColors();
  WeightUnit _weightUnit = WeightUnit.WEIGHT_UNIT_LB;
  BarbellConfig _barbell = _standardBarbell;
  double _bodyMix = 0;
  double? _bodySlid;
  double _cake = 0;
  double? _cakeSlid;
  bool _bodyChosen = false;
  bool _showFace = true;
  bool _figureHint = false;
  bool _figureMovesHint = false;

  /// Where this phone keeps [showFace].
  static const _showFaceKey = 'schlift-show-face';
  static const _figureHintKey = 'schlift-figure-hint-seen';
  static const _figureMovesHintKey = 'schlift-figure-moves-hint-seen';

  /// What a lifetime's calories can be counted in, the default first, and
  /// the one they are counted in, as the core says.
  List<Food> _foods = const [];
  Food? _food;

  SettingsProvider(this._account);

  static final _standardBarbell = BarbellConfig(
    lb: standardBarWeight(WeightUnit.WEIGHT_UNIT_LB),
    kg: standardBarWeight(WeightUnit.WEIGHT_UNIT_KG),
  )..freeze();

  WeightUnit get weightUnit => _weightUnit;
  List<Food> get foods => _foods;

  /// What their empty barbell weighs, in [weightUnit].
  double get barWeight => isMetricUnit(_weightUnit) ? _barbell.kg : _barbell.lb;

  /// How far from M (0) to F (1) the person's body is; 0 for an account
  /// that never said.
  double get bodyMix => _bodyMix;

  /// [bodyMix], or where the slider has been moved to and not yet let go:
  /// for a figure on the page the slider is on, which moves with it.
  double get bodyMixSlid => _bodySlid ?? _bodyMix;

  /// How much of a backside it has: -1 to 1, 0 as it is drawn. And while its
  /// slider is held, as [bodyMixSlid].
  double get cake => _cake;
  double get cakeSlid => _cakeSlid ?? _cake;

  /// The nearer of the two bodies there are flat charts and photos of.
  String get bodyFigure => _bodyMix < 0.5 ? 'm' : 'f';

  /// Whether the account has a body of its own ([bodyMix] is 0 until it
  /// does).
  bool get bodyChosen => _bodyChosen;

  /// Whether the body charts wear the person's emoji as a face: on until
  /// they turn it off, on this phone.
  bool get showFace => _showFace;

  Future<void> setShowFace(bool on) async {
    if (_showFace == on) return;
    _showFace = on;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(_showFaceKey, on);
  }

  /// Whether they have yet to see how a figure is turned, on this phone.
  bool get figureHint => _figureHint;

  /// The first figure they see says it, and no other.
  Future<void> figureHintSeen() async {
    _figureHint = false;
    await (await SharedPreferences.getInstance()).setBool(_figureHintKey, true);
  }

  /// Whether they have yet to see one that moves, which a tap stops.
  bool get figureMovesHint => _figureMovesHint;

  Future<void> figureMovesHintSeen() async {
    _figureMovesHint = false;
    await (await SharedPreferences.getInstance()).setBool(
      _figureMovesHintKey,
      true,
    );
  }

  /// The food totals are counted in (the core's `Account::food`); null
  /// until the foods are read.
  Food? get food => _food;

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

  /// Reads the settings from the account, and the foods. If either fails,
  /// what it shows stays as it was.
  Future<void> load() async {
    await _loadFoods();
    final kept = await SharedPreferences.getInstance();
    _showFace = kept.getBool(_showFaceKey) ?? true;
    _figureHint = !(kept.getBool(_figureHintKey) ?? false);
    _figureMovesHint = !(kept.getBool(_figureMovesHintKey) ?? false);
    final List<UserSetting> settings;
    try {
      settings = await _account.getSettings();
    } catch (e) {
      AppLogger.instance.warn('Settings', 'load failed', error: e);
      notifyListeners(); // the foods, if they came
      return;
    }
    var unit = WeightUnit.WEIGHT_UNIT_LB;
    var barbell = _standardBarbell;
    var body = 0.0;
    var cake = 0.0;
    var bodyChosen = false;
    var chosen = <double, Color>{};
    for (final setting in settings) {
      if (setting.whichSetting() == UserSetting_Setting.plateColors) {
        chosen = _parsePlateColors(setting.plateColors);
      } else if (setting.whichSetting() == UserSetting_Setting.weightUnit) {
        unit = setting.weightUnit.unit;
      } else if (setting.whichSetting() == UserSetting_Setting.barbell) {
        barbell = setting.barbell;
      } else if (setting.whichSetting() == UserSetting_Setting.bodyFigure) {
        body = setting.bodyFigure.mix;
        cake = setting.bodyFigure.cake;
        bodyChosen = true;
      }
    }
    _weightUnit = unit;
    _barbell = barbell;
    _bodyMix = body;
    _cake = cake;
    _bodyChosen = bodyChosen;
    _chosenColors = chosen;
    _plateColors = _colorsFor(unit, chosen);
    notifyListeners();
  }

  Future<void> _loadFoods() async {
    try {
      final listed = await _account.listFoods();
      _foods = listed.foods;
      _food = listed.hasCurrent() ? listed.current : null;
    } catch (e) {
      AppLogger.instance.warn('Settings', 'foods load failed', error: e);
    }
  }

  void clear() {
    _weightUnit = WeightUnit.WEIGHT_UNIT_LB;
    _barbell = _standardBarbell;
    _bodyMix = 0;
    _bodySlid = null;
    _cake = 0;
    _cakeSlid = null;
    _bodyChosen = false;
    _food = null;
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
      AppLogger.instance.warn(
        'Settings',
        'weight unit update failed',
        error: e,
      );
    }
  }

  /// Their empty barbell weighs [weight] (in [weightUnit]) from now on:
  /// shown at once, and back to the one before if the core doesn't record
  /// it. The other unit's stays as it was.
  Future<void> updateBarWeight(double weight) async {
    if (barWeight == weight) return;
    final before = _barbell;
    _barbell = isMetricUnit(_weightUnit)
        ? BarbellConfig(lb: before.lb, kg: weight)
        : BarbellConfig(lb: weight, kg: before.kg);
    notifyListeners();
    try {
      await _account.updateSetting(UserSetting(barbell: _barbell));
    } catch (e) {
      AppLogger.instance.warn('Settings', 'barbell update failed', error: e);
      _barbell = before;
      notifyListeners();
    }
  }

  /// Shows [mix] while the slider is held, without keeping it.
  void slideBody(double mix) {
    _bodySlid = mix;
    notifyListeners();
  }

  void slideCake(double cake) {
    _cakeSlid = cake;
    notifyListeners();
  }

  /// Draws the figure [mix] of the way from M to F from now on.
  Future<void> chooseBody(double mix) {
    _bodySlid = null;
    return _keepBody(mix, _cake);
  }

  /// Draws the figure with this much of a backside from now on.
  Future<void> chooseCake(double cake) {
    _cakeSlid = null;
    return _keepBody(_bodyMix, cake);
  }

  /// Shown at once, and back to the one before if the core doesn't record it.
  Future<void> _keepBody(double mix, double cake) async {
    final before = (_bodyMix, _cake, _bodyChosen);
    _bodyMix = mix;
    _cake = cake;
    _bodyChosen = true;
    notifyListeners();
    if (before == (mix, cake, true)) return;
    try {
      await _account.updateSetting(
        UserSetting(
          bodyFigure: BodyFigureConfig(mix: mix, cake: cake),
        ),
      );
    } catch (e) {
      AppLogger.instance.warn('Settings', 'body update failed', error: e);
      _bodyMix = before.$1;
      _cake = before.$2;
      _bodyChosen = before.$3;
      notifyListeners();
    }
  }

  /// Counts totals in [picked] (one of [foods]) from now on: shown at
  /// once, and back to the one before if the core doesn't record it.
  Future<void> chooseFood(Food picked) async {
    final before = _food;
    if (before?.key == picked.key) return;
    _food = picked;
    notifyListeners();
    try {
      await _account.updateSetting(
        UserSetting(foodUnit: FoodUnitConfig(key: picked.key)),
      );
    } catch (e) {
      AppLogger.instance.warn('Settings', 'food update failed', error: e);
      _food = before;
      notifyListeners();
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
      AppLogger.instance.warn(
        'Settings',
        'plate colours update failed',
        error: e,
      );
    }
  }

  static Map<double, Color> _parsePlateColors(PlateColorsConfig config) => {
    for (final plate in config.plates)
      plate.weight: ?colorFromHex(plate.hexColor),
  };
}
