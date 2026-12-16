/// The foods a lifetime's calories are counted in: the core lists them, with
/// their kcal, and says which one the account counts in
/// (core/src/foods.rs); their names and emoji are the copy's.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import 'weight_units.dart';

/// The food [key]'s name, plural ("Pickles"), and its emoji ("🥒").
(String, String) _copyOf(String key) {
  final f = copy.foods;
  return switch (key) {
    'burger' => (f.burger, f.burgerEmoji),
    'pickle' => (f.pickle, f.pickleEmoji),
    'rice' => (f.rice, f.riceEmoji),
    'banana' => (f.banana, f.bananaEmoji),
    'pizza' => (f.pizza, f.pizzaEmoji),
    'donut' => (f.donut, f.donutEmoji),
    'avocado' => (f.avocado, f.avocadoEmoji),
    'egg' => (f.egg, f.eggEmoji),
    'taco' => (f.taco, f.tacoEmoji),
    'gummy_bear' => (f.gummyBear, f.gummyBearEmoji),
    'tim_tam' => (f.timTam, f.timTamEmoji),
    'sausage_roll' => (f.sausageRoll, f.sausageRollEmoji),
    'meat_pie' => (f.meatPie, f.meatPieEmoji),
    'coke' => (f.coke, f.cokeEmoji),
    'beer' => (f.beer, f.beerEmoji),
    'avocado_toast' => (f.avocadoToast, f.avocadoToastEmoji),
    // Every food the core lists has a name (food_screen_test checks): this
    // is never shown.
    _ => (key, ''),
  };
}

/// The name of the food [key], plural ("Pickles").
String foodName(String key) => _copyOf(key).$1;

/// The emoji of the food [key] ("🥒").
String foodEmoji(String key) => _copyOf(key).$2;

/// The food [key] as the menu labels its total: "🥒 Pickles".
String foodLabel(String key) => '${foodEmoji(key)} ${foodName(key)}'.trim();

/// [kcal] counted in [food], short: "173", "1.2k", "3M".
String countIn(int kcal, Food food) => compactNumber(kcal / food.kcal);
