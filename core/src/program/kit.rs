//! What an exercise is done with, as people say it: how it loads
//! ([`EquipmentStyle`]), but a kettlebell is a kettlebell, though its weight
//! goes up as a dumbbell's does.

use serde::{Deserialize, Serialize};

use super::{EquipmentStyle, ExerciseDef};
use crate::pb::EquipmentKind;

/// What is held in place of the dumbbell an exercise loads as.
#[derive(Serialize, Deserialize, Clone, Copy, Debug, Default, PartialEq, Eq)]
#[serde(rename_all = "snake_case")]
pub enum Held {
    /// What its equipment says, or its name ("Kettlebell Swing").
    #[default]
    Usual,
    Kettlebell,
    /// A sandbag, a stone, whatever they have.
    Other,
}

/// What an exercise is shown, looked for and asked for as.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kit {
    Of(EquipmentStyle),
    Kettlebell,
    Other,
}

impl Kit {
    pub const ALL: [Kit; 8] = [
        Kit::Of(EquipmentStyle::Barbell),
        Kit::Of(EquipmentStyle::Dumbbell),
        Kit::Kettlebell,
        Kit::Of(EquipmentStyle::Machine),
        Kit::Of(EquipmentStyle::Cable),
        Kit::Of(EquipmentStyle::Bodyweight),
        Kit::Of(EquipmentStyle::Band),
        Kit::Other,
    ];

    pub fn word(self) -> &'static str {
        match self {
            Kit::Of(EquipmentStyle::Barbell) => "barbell",
            Kit::Of(EquipmentStyle::Dumbbell) => "dumbbell",
            Kit::Of(EquipmentStyle::Machine) => "machine",
            Kit::Of(EquipmentStyle::Cable) => "cable",
            Kit::Of(EquipmentStyle::Bodyweight) => "bodyweight",
            Kit::Of(EquipmentStyle::Band) => "band",
            Kit::Kettlebell => "kettlebell",
            Kit::Other => "other",
        }
    }

    pub fn from_word(word: &str) -> Option<Kit> {
        Self::ALL.into_iter().find(|kit| kit.word() == word)
    }

    pub fn from_proto(kind: i32) -> Option<Kit> {
        let named = |kit: &Kit| kit.to_proto() as i32 == kind;
        Self::ALL.into_iter().find(named)
    }

    pub fn to_proto(self) -> EquipmentKind {
        match self {
            Kit::Of(style) => style.to_proto(),
            Kit::Kettlebell => EquipmentKind::Kettlebell,
            Kit::Other => EquipmentKind::Other,
        }
    }

    /// How an exercise done with it is stored: how it loads, and what is
    /// held.
    pub fn stored(self) -> (EquipmentStyle, Held) {
        match self {
            Kit::Of(style) => (style, Held::Usual),
            Kit::Kettlebell => (EquipmentStyle::Dumbbell, Held::Kettlebell),
            Kit::Other => (EquipmentStyle::Dumbbell, Held::Other),
        }
    }
}

impl ExerciseDef {
    pub fn shown_as(&self) -> Kit {
        if self.equipment != EquipmentStyle::Dumbbell {
            return Kit::Of(self.equipment);
        }
        let named = || {
            let mut words = self.name.split_whitespace();
            words.any(|w| w.eq_ignore_ascii_case("kettlebell") || w.eq_ignore_ascii_case("kb"))
        };
        match self.held {
            Held::Kettlebell => Kit::Kettlebell,
            Held::Other => Kit::Other,
            Held::Usual if named() => Kit::Kettlebell,
            Held::Usual => Kit::Of(self.equipment),
        }
    }
}
