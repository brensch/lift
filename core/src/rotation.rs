//! The rotation check: what one pass through the rotation trains, what
//! is wrong with it, and what each workout outside it would add.
//!
//! A pass is each rotation workout once. Every lift counts the program's
//! `rotation_check.sets_per_lift` working sets, the same for every week,
//! so the check describes the rotation's shape and not this week's history
//! or time budget; sets are counted the way Home counts the week.

use std::collections::BTreeMap;

use crate::pb::{
    LibraryTemplate, RotationAddition, RotationCheck, RotationWarning, RotationWarningKind,
};
use crate::program::{Program, WorkoutDef};
use crate::volume::{muscle_number, trained_muscles, volume_rows};

/// A workout's lifts the program knows, each once.
fn lifts<'a>(program: &Program, workout: &'a WorkoutDef) -> Vec<&'a str> {
    let mut out: Vec<&str> = Vec::new();
    for ex in &workout.exercises {
        if program.knows(ex) && !out.contains(&ex.as_str()) {
            out.push(ex);
        }
    }
    out
}

/// The check over the program's workouts in rotation, in order. The
/// workouts out of rotation, and the [library] entries given (the ones the
/// user does not have), are each an addition when they train a tracked
/// muscle the pass trains none of.
pub fn rotation_check(program: &Program, library: &[LibraryTemplate]) -> RotationCheck {
    let rotation: Vec<&WorkoutDef> = program.workouts.iter().filter(|t| t.rotation).collect();
    let per_lift = program.rotation_check.sets_per_lift;

    let mut sets: BTreeMap<String, f32> = BTreeMap::new();
    for workout in &rotation {
        for ex in lifts(program, workout) {
            for (muscle, credit) in program.weights(ex) {
                *sets.entry(muscle).or_insert(0.0) += credit * per_lift;
            }
        }
    }
    let volume = volume_rows(program, &sets);
    // A tracked muscle no lift of the pass trains as one of its main ones.
    let trained: Vec<String> = rotation
        .iter()
        .flat_map(|w| trained_muscles(program, &w.exercises))
        .map(|(m, _)| m)
        .collect();
    let untrained: Vec<String> = program
        .muscle_list()
        .iter()
        .filter(|m| m.tracked && !trained.contains(&m.key))
        .map(|m| m.key.clone())
        .collect();

    let added = |exercises: &[String]| -> Vec<String> {
        let trains: Vec<String> = trained_muscles(program, exercises)
            .into_iter()
            .map(|(m, _)| m)
            .collect();
        untrained
            .iter()
            .filter(|m| trains.contains(m))
            .cloned()
            .collect()
    };
    let addition = |template_id: &str, library_id: &str, exercises: &[String]| {
        let keys = added(exercises);
        RotationAddition {
            template_id: template_id.to_string(),
            library_id: library_id.to_string(),
            muscles: keys.iter().map(|k| muscle_number(k)).collect(),
            muscle_keys: keys,
        }
    };
    let reserves = program
        .workouts
        .iter()
        .filter(|t| !t.rotation)
        .map(|t| addition(&t.id, "", &t.exercises));
    let entries = library.iter().map(|e| addition("", &e.id, &e.exercises));
    let additions: Vec<RotationAddition> = reserves
        .chain(entries)
        .filter(|a| !a.muscle_keys.is_empty())
        .collect();

    let mut warnings = Vec::new();
    if rotation.is_empty() {
        return RotationCheck {
            volume,
            warnings,
            additions,
        };
    }

    if !untrained.is_empty() {
        warnings.push(RotationWarning {
            kind: RotationWarningKind::Gap as i32,
            muscles: untrained.iter().map(|m| muscle_number(m)).collect(),
            muscle_keys: untrained.clone(),
            ..Default::default()
        });
    }

    let overlap = program.rotation_check.overlap_fraction;
    for (i, a) in rotation.iter().enumerate() {
        let a_lifts = lifts(program, a);
        for b in &rotation[i + 1..] {
            let b_lifts = lifts(program, b);
            let of = a_lifts.len().min(b_lifts.len());
            let shared = a_lifts.iter().filter(|ex| b_lifts.contains(ex)).count();
            if of > 0 && shared as f32 > overlap * of as f32 {
                warnings.push(RotationWarning {
                    kind: RotationWarningKind::Overlap as i32,
                    template_ids: vec![a.id.clone(), b.id.clone()],
                    shared: shared as i32,
                    of: of as i32,
                    ..Default::default()
                });
            }
        }
    }

    RotationCheck {
        volume,
        warnings,
        additions,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn template(id: &str, exercises: &[&str]) -> WorkoutDef {
        WorkoutDef {
            id: id.to_string(),
            name: id.to_string(),
            exercises: exercises.iter().map(|e| e.to_string()).collect(),
            rotation: true,
            notes: String::new(),
            from_library: String::new(),
            groups: Vec::new(),
        }
    }

    fn check(templates: &[WorkoutDef], library: &[LibraryTemplate]) -> RotationCheck {
        rotation_check(
            &Program::builtin().with_workouts(templates.to_vec()),
            library,
        )
    }

    /// The check with no library entries offered.
    fn pass(templates: &[WorkoutDef]) -> RotationCheck {
        check(templates, &[])
    }

    fn kinds(check: &RotationCheck) -> Vec<RotationWarningKind> {
        check
            .warnings
            .iter()
            .map(|w| RotationWarningKind::try_from(w.kind).unwrap())
            .collect()
    }

    fn sets(check: &RotationCheck, muscle: &str) -> f32 {
        check
            .volume
            .iter()
            .find(|v| v.key == muscle)
            .unwrap()
            .completed_sets_7d
    }

    /// Upper/lower covering everything evenly enough: no warnings, and
    /// sets per lift are three, times each muscle's weight.
    #[test]
    fn a_sound_rotation_has_no_warnings() {
        let check = pass(&[
            template(
                "upper",
                &[
                    "bench_press",
                    "barbell_row",
                    "overhead_press",
                    "barbell_curl",
                    "skull_crusher",
                ],
            ),
            template(
                "lower",
                &[
                    "squat",
                    "romanian_deadlift",
                    "hip_thrust",
                    "calf_raise",
                    "crunch",
                ],
            ),
        ]);
        assert_eq!(kinds(&check), vec![], "{:?}", check.volume);
        assert_eq!(check.volume.len(), 13, "the tracked muscles");
        // Bench 3; row's half a set 1.5 + curl 3.
        assert_eq!(sets(&check, "chest"), 3.0);
        assert_eq!(sets(&check, "biceps"), 4.5);
    }

    /// Nothing trains calves or core: one gap naming both.
    #[test]
    fn a_gap_names_every_untrained_muscle() {
        let check = pass(&[
            template(
                "a",
                &["bench_press", "barbell_row", "squat", "romanian_deadlift"],
            ),
            template(
                "b",
                &[
                    "overhead_press",
                    "pull_up",
                    "deadlift",
                    "barbell_curl",
                    "skull_crusher",
                ],
            ),
        ]);
        let gap = check
            .warnings
            .iter()
            .find(|w| w.kind == RotationWarningKind::Gap as i32)
            .expect("a gap");
        assert_eq!(gap.muscle_keys, ["calves", "core"]);
        assert_eq!(
            gap.muscles,
            [
                crate::pb::MuscleGroup::Calves as i32,
                crate::pb::MuscleGroup::Core as i32
            ]
        );
    }

    /// A reserve or a library entry adds the tracked muscles its lifts
    /// train (at least `recovery.min_credit` of a set) that the pass trains
    /// none of, in Home's order; one adding nothing is not listed, and a
    /// lift that barely loads a missing muscle adds nothing.
    #[test]
    fn additions_name_the_muscles_the_pass_misses() {
        let mut reserve = template("calves", &["calf_raise", "squat"]);
        reserve.rotation = false;
        let mut covered = template("more", &["bench_press"]);
        covered.rotation = false;
        let library = [
            LibraryTemplate {
                id: "core_and_calves".into(),
                exercises: vec!["crunch".to_string(), "calf_raise".to_string()],
                ..Default::default()
            },
            LibraryTemplate {
                id: "push".into(),
                exercises: vec!["bench_press".to_string()],
                ..Default::default()
            },
        ];
        let rotation = [
            template("a", &["bench_press", "squat"]),
            template("b", &["barbell_row", "romanian_deadlift"]),
            reserve,
            covered,
        ];
        let got: Vec<(String, String, Vec<String>)> = check(&rotation, &library)
            .additions
            .into_iter()
            .map(|a| (a.template_id, a.library_id, a.muscle_keys))
            .collect();
        let named = |t: &str, l: &str, m: &[&str]| {
            (
                t.to_string(),
                l.to_string(),
                m.iter().map(|k| k.to_string()).collect::<Vec<_>>(),
            )
        };
        assert_eq!(
            got,
            vec![
                named("calves", "", &["calves"]),
                named("", "core_and_calves", &["calves", "core"]),
            ]
        );

        // With nothing in rotation every muscle is missing: a reserve adds
        // all its lifts train.
        let mut alone = template("legs", &["squat", "calf_raise"]);
        alone.rotation = false;
        let additions = pass(&[alone]).additions;
        assert_eq!(additions.len(), 1);
        assert_eq!(
            additions[0].muscle_keys,
            ["quads", "glutes", "adductors", "calves"]
        );
        assert_eq!(
            additions[0].muscles,
            [
                crate::pb::MuscleGroup::Quads as i32,
                crate::pb::MuscleGroup::Glutes as i32,
                0,
                crate::pb::MuscleGroup::Calves as i32
            ]
        );
    }

    /// Overlap is over 70% of the smaller template's lifts: 3 of 4 is,
    /// 2 of 3 is not.
    #[test]
    fn overlap_is_measured_against_the_smaller_template() {
        let big = template(
            "big",
            &[
                "squat",
                "bench_press",
                "barbell_row",
                "overhead_press",
                "barbell_curl",
            ],
        );
        let near = template(
            "near",
            &["squat", "bench_press", "barbell_row", "calf_raise"],
        );
        let check = pass(&[big.clone(), near]);
        let overlap = check
            .warnings
            .iter()
            .find(|w| w.kind == RotationWarningKind::Overlap as i32)
            .expect("an overlap");
        assert_eq!(overlap.template_ids, vec!["big", "near"]);
        assert_eq!((overlap.shared, overlap.of), (3, 4));

        let apart = template("apart", &["squat", "bench_press", "calf_raise"]);
        assert!(!kinds(&pass(&[big, apart])).contains(&RotationWarningKind::Overlap));
    }
}
