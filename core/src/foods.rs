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
    ("avocado", 240),        // a whole one
    ("meat_pie", 400),       // a bakery one
    ("rice", 205),           // a cup, cooked
    ("whole_chicken", 2000), // a roast one, skin and all
    ("whole_hamster", 400),  // a plump one, about 180 g, fur and all
    ("regular_potato", 160), // a medium one, baked
    ("special_potato", 160), // a regular potato, but special
    ("gummy", 9),            // one gummy bear
    ("beer", 150),           // a can or a pint of regular
    ("diet_coke", 1),        // a can: about 1, which makes for big numbers
    ("magic", 80),           // a Melbourne magic: a double ristretto, three-quarters milk
    ("oat_latte", 130),      // a regular one
    ("pickle", 4),           // a dill spear
    ("octopus", 820),        // a whole one, about 1 kg
    ("gas_gallon", 31000),   // a US gallon of petrol: about 33.7 kWh
    ("egg", 78),             // a large one, boiled
    ("tim_tam", 95),         // one biscuit
    ("mint_slice", 70),      // one biscuit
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

/// The food `key` names, with its kcal, or the default if it is none of
/// [foods].
pub fn food(key: &str) -> Food {
    let &(key, kcal) = FOODS.iter().find(|&&(k, _)| k == key).unwrap_or(&FOODS[0]);
    Food {
        key: key.to_string(),
        kcal,
    }
}

/// Whether `key` is one of [foods].
pub fn knows(key: &str) -> bool {
    FOODS.iter().any(|&(k, _)| k == key)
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
        assert_eq!(food("pickle").kcal, 4);
        assert_eq!(food("space_icecream").key, DEFAULT_FOOD);
        assert_eq!(food("").key, DEFAULT_FOOD);
    }
}
