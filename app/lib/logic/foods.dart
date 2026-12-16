/// The foods a lifetime's calories are counted in: the core lists them, with
/// their kcal, and says which one the account counts in
/// (core/src/foods.rs); their names and emoji are the copy's.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import 'weight_units.dart';

/// The food [key]'s name ("Pickle"), and its emoji ("🥒").
(String, String) _copyOf(String key) {
  final f = copy.foods;
  return switch (key) {
    'burger' => (f.burger, f.burgerEmoji),
    'avocado' => (f.avocado, f.avocadoEmoji),
    'meat_pie' => (f.meatPie, f.meatPieEmoji),
    'rice' => (f.rice, f.riceEmoji),
    'whole_chicken' => (f.wholeChicken, f.wholeChickenEmoji),
    'whole_hamster' => (f.wholeHamster, f.wholeHamsterEmoji),
    'regular_potato' => (f.regularPotato, f.regularPotatoEmoji),
    'special_potato' => (f.specialPotato, f.specialPotatoEmoji),
    'gummy' => (f.gummy, f.gummyEmoji),
    'beer' => (f.beer, f.beerEmoji),
    'diet_coke' => (f.dietCoke, f.dietCokeEmoji),
    'magic' => (f.magic, f.magicEmoji),
    'oat_latte' => (f.oatLatte, f.oatLatteEmoji),
    'pickle' => (f.pickle, f.pickleEmoji),
    'octopus' => (f.octopus, f.octopusEmoji),
    'gas_gallon' => (f.gasGallon, f.gasGallonEmoji),
    'egg' => (f.egg, f.eggEmoji),
    'tim_tam' => (f.timTam, f.timTamEmoji),
    'mint_slice' => (f.mintSlice, f.mintSliceEmoji),
    // Every food the core lists has a name (food_screen_test checks): this
    // is never shown.
    _ => (key, ''),
  };
}

/// The name of the food [key] ("Pickle").
String foodName(String key) => _copyOf(key).$1;

/// The emoji of the food [key] ("🥒").
String foodEmoji(String key) => _copyOf(key).$2;

/// [kcal] counted in [food], short: "173", "1.2k", "3M".
String countIn(int kcal, Food food) => compactNumber(kcal / food.kcal);
