//! The foods a lifetime's calories can be counted in (the menu's "1.2k
//! burgers"): each by a key that names it for good, and the kcal in one.
//! The choice is a setting (`FoodUnitConfig`), kept by key, so foods can be
//! added, reordered or dropped here without touching what is stored. Their
//! names are the app's copy (`app/copy.yaml`, `foods`).

use crate::pb::Food;

/// What a total is counted in until the person picks: the first food.
pub const DEFAULT_FOOD: &str = "burger";

/// Every food, the default first: its key and its kcal, one as usually
/// eaten.
const FOODS: &[(&str, i32)] = &[
    // An average fast-food burger: a cheeseburger is about 300, a Big Mac
    // or a Whopper 550 to 650.
    ("burger", 500),
    ("pickle", 4),          // a dill spear
    ("rice", 205),          // a cup, cooked
    ("banana", 105),        // a medium one
    ("pizza", 285),         // a slice
    ("donut", 250),         // a glazed one
    ("avocado", 240),       // a whole one
    ("egg", 78),            // a large one, boiled
    ("taco", 170),          // a crunchy beef one
    ("gummy_bear", 9),      // one bear
    ("tim_tam", 95),        // one biscuit
    ("sausage_roll", 350),  // a bakery one
    ("meat_pie", 400),      // a bakery one
    ("coke", 140),          // a 375 ml can
    ("beer", 150),          // a can or a pint of regular
    ("avocado_toast", 300), // a slice
];

/// Every food a total can be counted in, the default first.
pub fn foods() -> Vec<Food> {
    FOODS
        .iter()
        .map(|&(key, kcal)| Food {
            key: key.to_string(),
            kcal,
        })
        .collect()
}

/// Whether `key` is one of [foods].
pub fn knows(key: &str) -> bool {
    FOODS.iter().any(|&(k, _)| k == key)
}

/// `key` if it is one of [foods], else the default: a choice made on a newer
/// app, of a food this one doesn't have, counts in burgers here.
pub fn food_or_default(key: &str) -> &str {
    if knows(key) {
        key
    } else {
        DEFAULT_FOOD
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_default_comes_first_and_every_key_is_unique_and_counts() {
        let foods = foods();
        assert_eq!(foods[0].key, DEFAULT_FOOD);
        assert_eq!(foods[0].kcal, 500, "a lifetime has always been in these");
        for (i, food) in foods.iter().enumerate() {
            assert!(food.kcal > 0, "{} has no kcal to divide by", food.key);
            assert!(
                foods[..i].iter().all(|f| f.key != food.key),
                "{} twice",
                food.key
            );
        }
    }

    #[test]
    fn an_unknown_key_counts_in_the_default() {
        assert_eq!(food_or_default("pickle"), "pickle");
        assert_eq!(food_or_default("space_icecream"), DEFAULT_FOOD);
        assert_eq!(food_or_default(""), DEFAULT_FOOD);
    }
}
