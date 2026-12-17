//! The body: its weight and measurements.

use super::*;

/// A body weight: one the person entered, at the tap's time, or one read
/// from Health, at when Health measured it. The account keeps every one;
/// the latest measured is the person's weight. Not a workout's, so it
/// stays off what session partners get.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyWeightMeasured {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub weight_kg: f32,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measured_at_ms: i64,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub from_health: bool,
}

/// Something the person starts measuring of their body besides their
/// weight (a waist, an arm, body fat): named by them, in a unit they say
/// (cm, in, %; or none). Its id is the event's. Like a body weight it is
/// the person's own, never a session partner's.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasureAdded {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub name: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub unit: String,
}

/// A body measure's name and unit, changed; its readings stay as they were.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasureEdited {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measure_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub name: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub unit: String,
}

/// A body measure no longer kept: it goes from the account, readings and
/// all.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasureRemoved {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measure_id: String,
}

/// What was measured at one time (the tap's): a value for each of some of
/// the body measures, in its unit.
#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasured {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measured_at_ms: i64,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub values: Vec<BodyMeasuredValue>,
}

#[derive(Serialize, Deserialize, Clone, Debug, PartialEq, Default)]
#[serde(default)]
pub struct BodyMeasuredValue {
    #[serde(skip_serializing_if = "crate::is_default")]
    pub measure_id: String,
    #[serde(skip_serializing_if = "crate::is_default")]
    pub value: f32,
}
