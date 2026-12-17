//! The scripted lifters: what each does with what it is given, session by
//! session.

use super::*;

/// Held this many sessions in a row with every rep hit is a stall.
pub(super) const STALL_SESSIONS: usize = 3;

pub(super) const A: [&str; 4] = ["squat", "barbell_row", "bench_press", "lateral_raise"];
pub(super) const B: [&str; 4] = ["squat", "overhead_press", "deadlift", "pull_up"];

fn alternating(n: usize, f: impl Fn(usize, &mut Session)) -> Vec<Session> {
    (0..n)
        .map(|i| {
            let mut s = Session {
                template_b: i % 2 == 1,
                ..Default::default()
            };
            f(i, &mut s);
            s
        })
        .collect()
}

/// About as strong as the slider said; the lateral raise (no slider
/// weight, a 20 lb opener) good for 30.
fn even(ex: &str) -> f32 {
    if ex == "lateral_raise" {
        1.5
    } else {
        1.0
    }
}

fn short_all_last(s: &mut Session) {
    let lifts = if s.template_b { B } else { A };
    s.short = lifts.iter().map(|ex| (*ex, 2)).collect();
}

pub(super) fn scenarios() -> Vec<Scenario> {
    vec![
        Scenario {
            id: "beginner",
            title: "Beginner, every rep",
            description: "Slider at 25%. StrongLifts A/B with a lateral raise and pull-ups, \
                          three days a week, every rep of every set done.",
            unit: WeightUnit::Lb,
            strength: 0.25,
            strength_factor: even,
            rest_factor: 1.0,
            answers: Answers::Never,
            sessions: alternating(18, |_, _| {}),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "intermediate_misses",
            title: "Misses every third session",
            description: "Slider at 55%. Every third session the last set of every lift \
                          comes up two reps short; everything else is hit.",
            unit: WeightUnit::Lb,
            strength: 0.55,
            strength_factor: even,
            rest_factor: 1.0,
            answers: Answers::Never,
            sessions: alternating(18, |i, s| {
                if i % 3 == 2 {
                    short_all_last(s);
                    s.note = "last set of every lift two reps short".into();
                }
            }),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "time_off",
            title: "Four weeks off, then seven",
            description: "Slider at 40%, every rep hit. Six sessions, four weeks off, six \
                          sessions (deadlift skipped throughout: a sore back), seven weeks \
                          off, six more.",
            unit: WeightUnit::Lb,
            strength: 0.4,
            strength_factor: even,
            rest_factor: 1.0,
            answers: Answers::Never,
            sessions: alternating(18, |i, s| {
                if i == 6 {
                    s.gap_days = 28 + 2;
                    s.note = "back after four weeks off".into();
                }
                if i == 12 {
                    s.gap_days = 49 + 2;
                    s.note = "back after seven weeks off".into();
                }
                if (6..12).contains(&i) && s.template_b {
                    s.skip = vec!["deadlift"];
                    s.note = if s.note.is_empty() {
                        "deadlift skipped".into()
                    } else {
                        format!("{}; deadlift skipped", s.note)
                    };
                }
            }),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "first_time",
            title: "First time: the ramp",
            description: "Slider at 50%, fresh account. The ramp opens at 60% of each \
                          starting weight. Squat is far stronger than the slider said \
                          (all six rungs), bench weaker (misses early), the rest near it.",
            unit: WeightUnit::Lb,
            strength: 0.5,
            strength_factor: |ex| match ex {
                "squat" => 1.6,
                "bench_press" => 0.8,
                "lateral_raise" => 1.5,
                _ => 1.0,
            },
            rest_factor: 1.0,
            answers: Answers::Never,
            sessions: alternating(8, |_, _| {}),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "override",
            title: "Override mid-way",
            description: "Slider at 40%, every rep hit. Before session 7 the lifter sets \
                          bench to 135 × 8 in the template editor; before session 9, \
                          lateral raise to 25 × 12 for 4 sets. Progression carries on \
                          from each.",
            unit: WeightUnit::Lb,
            strength: 0.4,
            strength_factor: even,
            rest_factor: 1.0,
            answers: Answers::Never,
            sessions: alternating(16, |i, s| {
                if i == 6 {
                    s.overrides = vec![SetOverrideRequest {
                        exercise: "bench_press".to_string(),
                        weight: 135.0,
                        reps: 8,
                        sets: None,
                    }];
                    s.note = "override: bench 135 × 8".into();
                }
                if i == 8 {
                    s.overrides = vec![SetOverrideRequest {
                        exercise: "lateral_raise".to_string(),
                        weight: 25.0,
                        reps: 12,
                        sets: Some(4),
                    }];
                    s.note = "override: lateral raise 25 × 12, 4 sets".into();
                }
            }),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "cooked",
            title: "Cooked: lowers the weight",
            description: "Slider at 50%. On sessions 5, 9 and 13 the lifter is cooked: \
                          after two squat sets they lower the weight 15% and hit every \
                          rep of the rest. The max should hold.",
            unit: WeightUnit::Lb,
            strength: 0.5,
            strength_factor: even,
            rest_factor: 1.0,
            answers: Answers::Never,
            sessions: alternating(16, |i, s| {
                if [4, 8, 12].contains(&i) {
                    s.lower = Some(("squat", 3, 0.15));
                    s.note = "squat lowered 15% after set 2".into();
                }
            }),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "stops_early",
            title: "Stops early",
            description: "Slider at 40%. Session 4 ends after one working set of the \
                          second lift; session 7 removes bench after its first set; \
                          session 12 ends after squat. Everything done is hit.",
            unit: WeightUnit::Lb,
            strength: 0.4,
            strength_factor: even,
            rest_factor: 1.0,
            answers: Answers::Never,
            sessions: alternating(16, |i, s| match i {
                3 => {
                    s.end_after = Some(("overhead_press", 1));
                    s.note = "ended after one OHP set".into();
                }
                6 => {
                    s.remove_after = Some(("bench_press", 1));
                    s.note = "bench removed after one set".into();
                }
                11 => {
                    s.end_after = Some(("squat", 99));
                    s.note = "ended after squat".into();
                }
                _ => {}
            }),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "previews",
            title: "Home previews",
            description: "Slider at 40%, every rep hit. Afterwards Home previews each \
                          template (and the five-lift Full Body).",
            unit: WeightUnit::Lb,
            strength: 0.4,
            strength_factor: even,
            rest_factor: 1.0,
            answers: Answers::Never,
            sessions: alternating(16, |_, _| {}),
            previews: true,
            preview_library: vec!["full_body"],
        },
        Scenario {
            id: "long_rests",
            title: "Learned timings: long rests",
            description: "Slider at 40%, every rep hit, but the lifter rests twice what \
                          the app asks between working sets. Once ten rests \
                          are on record, the plan uses the lifter's own and fits fewer \
                          sets into the hour.",
            unit: WeightUnit::Lb,
            strength: 0.4,
            strength_factor: even,
            rest_factor: 2.0,
            answers: Answers::Never,
            sessions: alternating(14, |_, _| {}),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "first_time_answers",
            title: "First time: the ramp, answered",
            description: "As the first time, and after every rung done in full the lifter \
                          answers how many more they could have done, truthfully: 5+ \
                          jumps to a rep in reserve on the max it implies (about a fifth \
                          heavier), 2–4 climbs the usual rung, 0–1 ends the ramp there.",
            unit: WeightUnit::Lb,
            strength: 0.5,
            strength_factor: |ex| match ex {
                "squat" => 1.6,
                "bench_press" => 0.8,
                "lateral_raise" => 1.5,
                _ => 1.0,
            },
            rest_factor: 1.0,
            answers: Answers::Ranges,
            sessions: alternating(4, |_, _| {}),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "first_time_jumps",
            title: "First time: the ramp, jumped",
            description: "A kilogram lifter on their first time who, after every rung \
                          done in full with two or more left, types a specific jump: what \
                          would leave a rep in reserve on five at their true max. The \
                          ramp goes on from there; 0–1 ends it.",
            unit: WeightUnit::Kg,
            strength: 0.5,
            strength_factor: |ex| match ex {
                "squat" => 1.8,
                "bench_press" => 1.3,
                _ => 1.0,
            },
            rest_factor: 1.0,
            answers: Answers::Jumps,
            sessions: alternating(3, |_, _| {}),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "first_time_overshoot",
            title: "First time: overshot",
            description: "Slider at 50%, fresh account, answering truthfully. Before the \
                          first rung the lifter types a weight far too heavy: squat at \
                          130% of their true 5-rep max, bench at 115%, OHP at 145%. A rung \
                          under three reps steps the ramp down a fifth and gives no max; \
                          the ramp settles from the rung that ends it.",
            unit: WeightUnit::Lb,
            strength: 0.5,
            strength_factor: even,
            rest_factor: 1.0,
            answers: Answers::Ranges,
            sessions: alternating(4, |i, s| {
                if i == 0 {
                    s.open_at = vec![("squat", 1.3), ("bench_press", 1.15)];
                    s.note = "ramp started too heavy: squat 130%, bench 115%".into();
                }
                if i == 1 {
                    s.open_at = vec![("overhead_press", 1.45)];
                    s.note = "ramp started too heavy: OHP 145%".into();
                }
            }),
            previews: false,
            preview_library: vec![],
        },
        Scenario {
            id: "kilograms",
            title: "Kilograms",
            description: "A kilogram user, slider at 35%. Every fourth session the last \
                          set of every lift is two reps short.",
            unit: WeightUnit::Kg,
            strength: 0.35,
            strength_factor: even,
            rest_factor: 1.0,
            answers: Answers::Never,
            sessions: alternating(16, |i, s| {
                if i % 4 == 3 {
                    short_all_last(s);
                    s.note = "last set of every lift two reps short".into();
                }
            }),
            previews: false,
            preview_library: vec![],
        },
    ]
}
