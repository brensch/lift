//! The apps whose exports Schlift reads, one module each. A format says
//! whether a header is its app's and reads the rows under it into a
//! [`Builder`]: its workouts, their sets with weights as the file writes
//! them, and the unit the file says they're in. Everything after that
//! (checking each set, the unit, matching lifts, the preview, the import)
//! is the same for every app.
//!
//! Bringing in another app: a module here with a [`Format`], added to
//! [`FORMATS`], and a test of an export of it in `tests.rs`.

mod hevy;
pub(super) mod strong;
mod stronglifts;

use super::text::Columns;
use super::{Builder, Source};
use crate::weight_units::AppWeightUnit;

/// One app's CSV export.
pub(super) trait Format: Sync {
    /// The app: its key, as the preview gives it, and its name.
    fn source(&self) -> Source;

    /// Whether a header (its columns, by name) is this app's.
    fn reads(&self, columns: &Columns) -> bool;

    /// The rows under the header into `out`: each with its line (from 0,
    /// under the header) for the problems it has; no blank ones.
    fn read(
        &self,
        rows: &[(usize, Vec<String>)],
        columns: &Columns,
        at: &Reading,
        out: &mut Builder,
    );
}

/// What a format reads an export with, besides the export.
pub(super) struct Reading {
    /// The account's unit: what a file that leaves a unit to the app (as
    /// Strong's `Distance` does) means by it.
    pub unit: AppWeightUnit,
    /// The phone's offset from UTC, seconds east: what a local time
    /// without one is in.
    pub utc_offset: i64,
}

/// Every app read, in the order a header is tried: one whose header could
/// pass for another's goes before it.
pub(super) const FORMATS: &[&dyn Format] =
    &[&hevy::Hevy, &stronglifts::StrongLifts, &strong::Strong];
