/// The foods a lifetime's calories are counted in: the core lists them, with
/// their kcal (core/src/foods.rs); their names are the copy's.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import 'weight_units.dart';

/// The name of the food [key], plural: the total's label ("Pickles").
String foodName(String key) {
  final f = copy.foods;
  return switch (key) {
    'burger' => f.burger,
    'pickle' => f.pickle,
    'rice' => f.rice,
    'banana' => f.banana,
    'pizza' => f.pizza,
    'donut' => f.donut,
    'avocado' => f.avocado,
    'egg' => f.egg,
    'taco' => f.taco,
    'gummy_bear' => f.gummyBear,
    'tim_tam' => f.timTam,
    'sausage_roll' => f.sausageRoll,
    'meat_pie' => f.meatPie,
    'coke' => f.coke,
    'beer' => f.beer,
    'avocado_toast' => f.avocadoToast,
    // Every food the core lists has a name (food_sheet_test checks): this
    // is never shown.
    _ => key,
  };
}

/// [kcal] counted in [food], short: "173", "1.2k", "3M".
String countIn(int kcal, Food food) => compactNumber(kcal / food.kcal);
