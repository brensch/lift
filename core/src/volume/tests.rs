//! Sets counted per muscle, and what is suggested from them.

use super::*;
use crate::collections::FastMap;
use crate::pb::{CompletedSet, NextRule, ProposedSet, Workout};
use crate::program::{Next, Weekday, WorkoutDef};
use crate::recovery::{per_muscle_recovery, MuscleRecovery};

fn record_with_sets(at: i64, sets: &[(&str, bool)]) -> WorkoutRecord {
    let mut proposed = Vec::new();
    let mut completed = Vec::new();
    for (i, (ex, warmup)) in sets.iter().enumerate() {
        let id = format!("s{i}");
        proposed.push(ProposedSet {
            id: id.clone(),
            exercise: ex.to_string(),
            target_reps: 10,
            warmup: *warmup,
            ..Default::default()
        });
        completed.push(CompletedSet {
            proposed_set_id: id,
            actual_reps: 10,
            actual_weight: 100.0,
            ended_at_ms: at,
            ..Default::default()
        });
    }
    WorkoutRecord {
        workout: Workout {
            id: format!("w{at}"),
            started_at_ms: at - 3_600_000,
            ended_at_ms: at,
            ..Default::default()
        },
        proposed_sets: proposed,
        completed_sets: completed,
        heart_rate: Vec::new(),
        exercise_logs: Vec::new(),
        ..Default::default()
    }
}

fn volume_for(volume: &[MuscleVolume], muscle: &str) -> f32 {
    volume
        .iter()
        .find(|v| v.key == muscle)
        .unwrap()
        .completed_sets_7d
}

fn keys<T>(list: &[T], key: impl Fn(&T) -> &str) -> Vec<String> {
    list.iter().map(|x| key(x).to_string()).collect()
}

/// A set counts its lift's weights: three bench sets are 3.0 chest
/// and 1.5 each for triceps and shoulders. Every tracked muscle has a
/// row, and only those.
#[test]
fn secondary_muscles_get_half_credit() {
    let now_ms = 1_000_000_000;
    let history = vec![record_with_sets(
        now_ms - 3_600_000,
        &[
            ("bench_press", false),
            ("bench_press", false),
            ("bench_press", false),
        ],
    )];
    let volume = muscle_volume(
        &Program::builtin_before(),
        crate::muscles::standard_groups(),
        &history,
        now_ms,
    );
    assert_eq!(volume_for(&volume, "chest"), 3.0);
    assert_eq!(volume_for(&volume, "triceps"), 1.5);
    assert_eq!(volume_for(&volume, "shoulders"), 1.5);
    assert_eq!(volume_for(&volume, "quads"), 0.0);
    let tracked = Program::builtin_before()
        .muscles
        .iter()
        .filter(|m| m.tracked)
        .count();
    assert_eq!(
        volume.len(),
        tracked,
        "one entry per tracked muscle, always"
    );
    assert!(volume.iter().all(|v| v.key != "forearms"), "not tracked");
    assert_eq!(volume[0].key, "chest");
}

/// Warmups count 0, and sets older than 7 days fall out of the window.
#[test]
fn warmups_and_old_sets_are_excluded() {
    let now_ms = 1_000_000_000;
    let history = vec![
        record_with_sets(now_ms - 3_600_000, &[("squat", true), ("squat", false)]),
        record_with_sets(now_ms - 7 * DAY_MS - 100, &[("squat", false)]),
    ];
    let volume = muscle_volume(
        &Program::builtin_before(),
        crate::muscles::standard_groups(),
        &history,
        now_ms,
    );
    assert_eq!(volume_for(&volume, "quads"), 1.0);
}

fn template(id: &str, exercises: &[&str]) -> WorkoutDef {
    WorkoutDef {
        id: id.to_string(),
        name: id.to_string(),
        exercises: exercises.iter().map(|e| e.to_string()).collect(),
        rotation: true,
        notes: String::new(),
        groups: Vec::new(),
        lifts: Default::default(),
        settings: Default::default(),
    }
}

fn suggest(
    templates: &[WorkoutDef],
    history: &[WorkoutRecord],
    now_ms: i64,
    last: &FastMap<String, i64>,
) -> Option<Suggestion> {
    let program = Program::builtin_before().with_workouts(templates.to_vec());
    suggest_template(
        &program,
        &muscle_volume(&program, crate::muscles::standard_groups(), history, now_ms),
        &per_muscle_recovery(&program, history),
        now_ms,
        last,
        0,
    )
}

/// The template closing the most of the week's gaps wins, and the
/// reason names the muscles it scored on with their sets and target.
#[test]
fn suggestion_picks_the_biggest_deficit() {
    let now_ms = 1_000_000_000;
    // Ten leg extensions three days ago: quads covered and rested, so
    // legs closes only glutes' and adductors' gaps (1.5 each from the
    // squat) and pull back's, biceps', rear delts' and traps' (10.5).
    let history = vec![record_with_sets(
        now_ms - 3 * 86_400_000,
        &[("leg_extension", false); 10],
    )];
    let templates = vec![
        template("legs", &["squat", "leg_extension"]),
        template("pull", &["barbell_row", "barbell_curl"]),
    ];
    let got = suggest(&templates, &history, now_ms, &FastMap::default()).expect("a suggestion");
    assert_eq!(got.template_id, "pull");
    assert_eq!(
        keys(&got.reason.behind, |m| &m.key),
        ["back", "traps", "rear_delts", "biceps"],
        "all ten behind: in Home's order"
    );
    assert_eq!(got.reason.behind[0].sets_7d, 0.0);
    assert_eq!(
        got.reason.behind[0].target,
        Program::builtin_before().volume.target_low
    );
    assert!(got.reason.recovering.is_empty());
    assert!(!got.reason.fallback);
}

/// A muscle still recovering scores nothing, however far behind: a
/// squat yesterday rules quads, glutes and adductors out (legs opens on
/// the Romanian deadlift, so it is still in) and the reason says for
/// how long.
#[test]
fn recovering_muscles_score_nothing() {
    let now_ms = 1_000_000_000;
    let history = vec![record_with_sets(
        now_ms - 20 * 3_600_000,
        &[("squat", false)],
    )];
    let templates = vec![
        template("legs", &["romanian_deadlift", "squat", "hip_thrust"]),
        template("arms", &["barbell_curl"]),
    ];
    let got = suggest(&templates, &history, now_ms, &FastMap::default()).expect("a suggestion");
    // Legs: glutes and adductors (9.5 behind) and quads (9)
    // recovering, so only hamstrings count (3.75 sets: the RDL's three
    // and a quarter of the hip thrust's); arms: biceps (3). Within a
    // fifth, so tied, and neither started: the higher score.
    assert_eq!(got.template_id, "legs");
    let recovering: Vec<(&str, i32)> = got
        .reason
        .recovering
        .iter()
        .map(|r| (r.key.as_str(), r.hours_remaining))
        .collect();
    assert_eq!(
        recovering,
        vec![("glutes", 27), ("adductors", 27), ("quads", 27)]
    );
    assert_eq!(keys(&got.reason.behind, |m| &m.key), ["hamstrings"]);
}

/// Within 20% of the best score is a tie, and the tie goes to the
/// template started least recently. Past 20% the higher score wins
/// whoever was started last.
#[test]
fn ties_within_a_fifth_go_to_the_least_recent() {
    let now_ms = 1_000_000_000;
    // Nothing done: big closes 16.5 sets of gaps, pull 10.5.
    let big = template("big", &["bench_press", "barbell_row", "barbell_curl"]);
    let pull = template("pull", &["barbell_row", "barbell_curl"]);
    let mut last = FastMap::default();
    last.insert("big".to_string(), now_ms - 86_400_000);
    last.insert("pull".to_string(), now_ms - 2 * 86_400_000);
    // 10.5 is under 80% of 16.5: big wins though started since.
    let got = suggest(&[big.clone(), pull], &[], now_ms, &last).unwrap();
    assert_eq!(got.template_id, "big");

    // Core 5 behind as well, and the crunch closes 3 of it: 13.5
    // against 16.5 is a tie, and the template started earlier wins it.
    let pull_core = template("pull_core", &["barbell_row", "barbell_curl", "crunch"]);
    last.insert("pull_core".to_string(), now_ms - 2 * 86_400_000);
    let history = vec![record_with_sets(
        now_ms - 3 * 86_400_000,
        &[("crunch", false); 5],
    )];
    let got = suggest(&[big.clone(), pull_core.clone()], &history, now_ms, &last).unwrap();
    assert_eq!(got.template_id, "pull_core", "it won the tie on its score");

    // Started more recently than big: big wins the tie.
    last.insert("pull_core".to_string(), now_ms - 2 * 3_600_000);
    let got = suggest(&[big, pull_core], &history, now_ms, &last).unwrap();
    assert_eq!(got.template_id, "big");
}

/// A template whose first lift's muscle is recovering is left out,
/// however far behind the rest of it is; when every template is, the
/// one whose first lift recovers soonest, and the reason says so.
#[test]
fn a_recovering_first_lift_leaves_the_template_out() {
    let now_ms = 1_000_000_000;
    // Bench started 21 hours ago: chest has 27 hours to go, triceps 15.
    let history = vec![record_with_sets(
        now_ms - 20 * 3_600_000,
        &[("bench_press", false)],
    )];
    let push = template("push", &["bench_press", "overhead_press", "lateral_raise"]);
    let arms = template("arms", &["barbell_curl"]);
    let got = suggest(&[push.clone(), arms], &history, now_ms, &FastMap::default()).unwrap();
    assert_eq!(got.template_id, "arms", "push opens on chest");
    assert!(got.reason.first_lift_recovering.is_none());

    // Only templates that open on something recovering: the one that
    // comes back first, whoever is behind.
    let dips = template("dips", &["skull_crusher", "barbell_curl"]);
    let got = suggest(&[push, dips], &history, now_ms, &FastMap::default()).unwrap();
    assert_eq!(got.template_id, "dips", "triceps back before chest");
    let waiting = got.reason.first_lift_recovering.expect("says so");
    assert_eq!(
        (waiting.key.as_str(), waiting.hours_remaining),
        ("triceps", 15)
    );
    assert!(!got.reason.fallback);
}

/// Nothing recovered and behind: the rotation template started least
/// recently, flagged as the fallback.
#[test]
fn nothing_behind_falls_back_to_the_least_recent() {
    let now_ms = 1_000_000_000;
    // Quads rested and past ten this week, and glutes and adductors at
    // ten from the squat's half a set each.
    let history = vec![record_with_sets(
        now_ms - 3 * 86_400_000,
        &[("squat", false); 20],
    )];
    let templates = vec![template("a", &["squat"]), template("b", &["leg_press"])];
    let mut last = FastMap::default();
    last.insert("a".to_string(), now_ms - 2 * 86_400_000);
    last.insert("b".to_string(), now_ms - 5 * 86_400_000);
    let got = suggest(&templates, &history, now_ms, &last).expect("a suggestion");
    assert_eq!(got.template_id, "b");
    assert!(got.reason.fallback);
    assert!(got.reason.behind.is_empty());
}

/// Reserves are never suggested, however far behind; with nothing in
/// rotation there is no suggestion.
#[test]
fn reserves_are_never_suggested() {
    let now_ms = 1_000_000_000;
    let mut legs = template("legs", &["squat", "romanian_deadlift"]);
    legs.rotation = false;
    let arms = template("arms", &["barbell_curl"]);
    let got = suggest(&[legs.clone(), arms], &[], now_ms, &FastMap::default()).unwrap();
    assert_eq!(got.template_id, "arms");
    assert!(suggest(&[legs], &[], now_ms, &FastMap::default()).is_none());
}

/// The rotation in order: the one after the last started, round and
/// round, the first when none has been; recovery and volume don't
/// skip one.
#[test]
fn sequence_goes_in_order() {
    let mut program = Program::builtin_before().with_workouts(vec![
        template("a", &["squat"]),
        template("b", &["bench_press"]),
        template("c", &["deadlift"]),
    ]);
    program.next = Next::Sequence;
    let pick = |last: &[(&str, i64)]| {
        let last: FastMap<String, i64> =
            last.iter().map(|(id, at)| (id.to_string(), *at)).collect();
        let s = suggest_template(&program, &[], &[], 1_000_000, &last, 0).unwrap();
        assert_eq!(s.reason.rule, NextRule::Sequence as i32);
        s.template_id
    };
    assert_eq!(pick(&[]), "a");
    assert_eq!(pick(&[("a", 10), ("b", 20)]), "c");
    assert_eq!(pick(&[("a", 10), ("b", 20), ("c", 30)]), "a");
    // A workout outside the rotation doesn't move it.
    assert_eq!(pick(&[("b", 20), ("reserve", 40)]), "c");
}

/// By the day: today's workout, unless it's been started today; then
/// the next day that has one. The day is the phone's, by its offset.
#[test]
fn schedule_reads_the_day() {
    let mut program = Program::builtin_before().with_workouts(vec![
        template("upper", &["bench_press"]),
        template("lower", &["squat"]),
    ]);
    program.next = Next::Schedule;
    program.schedule = BTreeMap::from([
        (Weekday::Mon, "upper".to_string()),
        (Weekday::Thu, "lower".to_string()),
    ]);
    // Monday 3 March 2025, 10:00 UTC.
    let monday = 1_740_996_000_000;
    assert_eq!(Weekday::of(monday, 0), Weekday::Mon);
    let pick = |now_ms: i64, last: &[(&str, i64)], offset: i64| {
        let last: FastMap<String, i64> =
            last.iter().map(|(id, at)| (id.to_string(), *at)).collect();
        let s = suggest_template(&program, &[], &[], now_ms, &last, offset).unwrap();
        assert_eq!(s.reason.rule, NextRule::Schedule as i32);
        (s.template_id, s.reason.days_until)
    };
    assert_eq!(pick(monday, &[], 0), ("upper".to_string(), 0));
    // Done this morning: Thursday's is next.
    assert_eq!(
        pick(monday, &[("upper", monday - 3_600_000)], 0),
        ("lower".to_string(), 3)
    );
    // Tuesday: Thursday's, two days off.
    assert_eq!(pick(monday + 86_400_000, &[], 0), ("lower".to_string(), 2));
    // Eleven hours behind UTC it's still Sunday: Monday's, tomorrow.
    assert_eq!(pick(monday, &[], -11 * 3600), ("upper".to_string(), 1));
    // One day a week, done today: the same day next week.
    program.schedule = BTreeMap::from([(Weekday::Mon, "upper".to_string())]);
    let pick_one = suggest_template(
        &program,
        &[],
        &[],
        monday,
        &FastMap::from_iter([("upper".to_string(), monday - 60_000)]),
        0,
    )
    .unwrap();
    assert_eq!(pick_one.reason.days_until, 7);
}

/// When the suggestion is due: in order, `rest_hours` after the last
/// start; by volume, no sooner than that and not before its first
/// lift's muscle has recovered; by the day, the start of its day; and
/// nothing done yet, now.
#[test]
fn due_by_each_rule() {
    const H: i64 = 3_600_000;
    let mut program = Program::builtin_before().with_workouts(vec![
        template("a", &["squat"]),
        template("b", &["bench_press"]),
    ]);
    program.rest_hours = 48;
    let now = 1_740_996_000_000;
    let last = FastMap::from_iter([("a".to_string(), now - 10 * H)]);
    let due = |p: &Program, recovery: &[MuscleRecovery], last: &FastMap<String, i64>| {
        suggest_template(p, &[], recovery, now, last, 0)
            .unwrap()
            .reason
            .due_at_ms
    };

    program.next = Next::Sequence;
    assert_eq!(
        due(&program, &[], &FastMap::default()),
        0,
        "nothing done: now"
    );
    assert_eq!(due(&program, &[], &last), now + 38 * H);

    // By volume, with b alone: its chest recovers in 60 hours, later
    // than the rest.
    let mut program =
        Program::builtin_before().with_workouts(vec![template("b", &["bench_press"])]);
    program.rest_hours = 48;
    program.next = Next::Volume;
    let chest = MuscleRecovery {
        muscle: "chest".to_string(),
        last_trained_at_ms: now - 12 * H,
        recovered_at_ms: now + 60 * H,
    };
    assert_eq!(
        due(&program, std::slice::from_ref(&chest), &last),
        now + 60 * H
    );
    // Recovered already: the rest decides.
    let rested = MuscleRecovery {
        recovered_at_ms: now - H,
        ..chest
    };
    assert_eq!(due(&program, &[rested], &last), now + 38 * H);

    // By the day: Thursday's, from the start of Thursday.
    program.next = Next::Schedule;
    program.schedule = BTreeMap::from([(Weekday::Thu, "b".to_string())]);
    let monday_midnight = now - 10 * H;
    assert_eq!(due(&program, &[], &last), monday_midnight + 3 * DAY_MS);
}

/// The week ahead: each workout as if the one before were done when
/// it was due. In order, one every `rest_hours`; by volume, each waits
/// for its first lift's muscle, which the one before tired.
#[test]
fn upcoming_chains_each_on_the_last() {
    const H: i64 = 3_600_000;
    let now = 1_740_996_000_000;
    let mut program = Program::builtin_before().with_workouts(vec![
        template("a", &["squat"]),
        template("b", &["bench_press"]),
    ]);
    program.rest_hours = 48;
    program.next = Next::Sequence;
    let last = FastMap::from_iter([("b".to_string(), now - 10 * H)]);
    let got = upcoming(
        (&program, crate::muscles::standard_groups()),
        &[] as &[WorkoutRecord],
        &[],
        now..i64::MAX,
        &last,
        0,
        3,
    );
    assert_eq!(
        got,
        vec![
            ("a".to_string(), now + 38 * H),
            ("b".to_string(), now + 86 * H),
            ("a".to_string(), now + 134 * H),
        ]
    );

    // By volume with one workout: it waits for its own muscle each
    // time, never sooner than the rest.
    let mut program = Program::builtin_before().with_workouts(vec![template("a", &["squat"])]);
    program.rest_hours = 24;
    program.next = Next::Volume;
    let got = upcoming(
        (&program, crate::muscles::standard_groups()),
        &[] as &[WorkoutRecord],
        &[],
        now..i64::MAX,
        &FastMap::default(),
        0,
        2,
    );
    assert_eq!(got[0], ("a".to_string(), 0), "nothing done: now");
    let quads = program.recovery_hours("quads").max(24);
    assert_eq!(got[1], ("a".to_string(), now + quads * H));
}

/// Weeks ahead: none due at or after the span's end, and the rotation
/// keeps its rhythm to the last week. The week's volume is the window
/// up to each pick, the projected sets leaving it as it moves on; were
/// they never to leave, every muscle would look done by week two.
#[test]
fn upcoming_weeks_ahead_keeps_the_rhythm() {
    let now = 1_740_996_000_000;
    let mut program = Program::builtin_before().with_workouts(vec![
        template("a", &["squat", "leg_curl"]),
        template("b", &["bench_press", "overhead_press"]),
        template("c", &["barbell_row", "lat_pulldown"]),
    ]);
    program.rest_hours = 24;
    program.next = Next::Volume;
    let end = now + 42 * DAY_MS;
    let got = upcoming(
        (&program, crate::muscles::standard_groups()),
        &[] as &[WorkoutRecord],
        &[],
        now..end,
        &FastMap::default(),
        0,
        100,
    );
    assert!(got.iter().all(|(_, due)| *due < end));
    let week = |n: i64| {
        let from = now + n * 7 * DAY_MS;
        got.iter()
            .filter(|(_, due)| (from..from + 7 * DAY_MS).contains(due))
            .map(|(id, _)| id.as_str())
            .collect::<Vec<_>>()
    };
    let (second, last) = (week(1), week(5));
    assert!(!second.is_empty());
    assert_eq!(second.len(), last.len(), "{second:?} then {last:?}");
    for id in ["a", "b", "c"] {
        assert!(last.contains(&id), "{id} still comes round: {last:?}");
    }
}

/// With no rest the week still goes round the rotation, each after
/// the one before; and a freestyle workout (no template) is rest's
/// last start too.
#[test]
fn upcoming_without_rest_and_after_freestyle() {
    const H: i64 = 3_600_000;
    let now = 1_740_996_000_000;
    let mut program = Program::builtin_before().with_workouts(vec![
        template("a", &["squat"]),
        template("b", &["bench_press"]),
    ]);
    program.rest_hours = 0;
    program.next = Next::Sequence;
    let last = FastMap::from_iter([("b".to_string(), now - 10 * H)]);
    let ids: Vec<String> = upcoming(
        (&program, crate::muscles::standard_groups()),
        &[] as &[WorkoutRecord],
        &[],
        now..i64::MAX,
        &last,
        0,
        4,
    )
    .into_iter()
    .map(|(id, _)| id)
    .collect();
    assert_eq!(ids, ["a", "b", "a", "b"]);

    program.rest_hours = 48;
    let last = FastMap::from_iter([
        ("b".to_string(), now - 100 * H),
        (String::new(), now - 10 * H),
    ]);
    let got = upcoming(
        (&program, crate::muscles::standard_groups()),
        &[] as &[WorkoutRecord],
        &[],
        now..i64::MAX,
        &last,
        0,
        1,
    );
    assert_eq!(got[0], ("a".to_string(), now + 38 * H));
}

/// A muscle's own target is its band on Home and what the suggestion
/// scores it against.
#[test]
fn a_muscles_own_target() {
    let mut program = Program::clone(&Program::builtin_before());
    program
        .muscles
        .iter_mut()
        .find(|m| m.key == "shoulders")
        .unwrap()
        .target = Some(crate::program::Band { low: 16, high: 24 });
    let rows = volume_rows(
        &program,
        crate::muscles::standard_groups(),
        &BTreeMap::new(),
    );
    let shoulders = rows.iter().find(|r| r.key == "shoulders").unwrap();
    assert_eq!((shoulders.target_low, shoulders.target_high), (16, 24));
    let chest = rows.iter().find(|r| r.key == "chest").unwrap();
    assert_eq!(
        (chest.target_low, chest.target_high),
        (program.volume.target_low, program.volume.target_high)
    );
}

/// A muscle of the program's own is counted, shown and aimed at like
/// a built-in one: forearms tracked, a hammer curl behind it.
#[test]
fn a_muscle_of_its_own() {
    let now_ms = 1_000_000_000;
    let mut program = Program::builtin_before().with_workouts(vec![
        template("grip", &["hammer_curl", "shrug"]),
        template("calves", &["calf_raise"]),
    ]);
    for m in &mut program.muscles {
        m.tracked = m.key == "forearms" || m.key == "calves";
    }
    // Calves done this week; forearms not.
    let history = vec![record_with_sets(
        now_ms - 3 * 86_400_000,
        &[("calf_raise", false); 10],
    )];
    let volume = muscle_volume(
        &program,
        crate::muscles::standard_groups(),
        &history,
        now_ms,
    );
    assert_eq!(keys(&volume, |v| &v.key), ["forearms", "calves"]);
    let got = suggest_template(
        &program,
        &volume,
        &crate::recovery::per_muscle_recovery(&program, &history),
        now_ms,
        &FastMap::default(),
        0,
    )
    .unwrap();
    assert_eq!(got.template_id, "grip");
    assert_eq!(keys(&got.reason.behind, |m| &m.key), ["forearms"]);
}

/// The workout suggested by small muscles, `hours` after `lifts` were done.
fn suggest_small(templates: &[WorkoutDef], lifts: &[(&str, usize)], hours: i64) -> Suggestion {
    let now_ms = 1_000_000_000_000;
    let program = Program::builtin_small().with_workouts(templates.to_vec());
    let sets: Vec<(&str, bool)> = lifts
        .iter()
        .flat_map(|(ex, n)| std::iter::repeat_n((*ex, false), *n))
        .collect();
    // Recovery counts from when a workout started, an hour before its end.
    let history = vec![record_with_sets(now_ms - (hours - 1) * 3_600_000, &sets)];
    let groups = MuscleGroups::default();
    let week = weekly_sets(&program, &history, now_ms);
    let standing = Standing {
        program: &program,
        groups: &groups,
        sets: &week,
        recovery: &per_muscle_recovery(&program, &history),
    };
    super::suggest(standing, now_ms, &FastMap::default(), 0).unwrap()
}

/// A workout waits while over half of what its first lift is for recovers,
/// by size: the middle traps and rhomboids tired from face pulls leave the
/// lats to row with; pull-ups don't, nor the bench another bench.
#[test]
fn a_small_tired_muscle_keeps_nobody_from_their_row() {
    let push = template("push", &["bench_press", "overhead_press"]);
    let pull = template("pull", &["barbell_row", "barbell_curl"]);
    let both = [push.clone(), pull.clone()];
    let day = |lifts: &[(&str, usize)]| suggest_small(&both, lifts, 24);

    let got = day(&[("bench_press", 4), ("face_pull", 4)]);
    assert_eq!(got.template_id, "pull");
    assert!(got.reason.first_lift_recovering.is_none());

    // Alone, it is due as soon as its lats are, and not when the last of
    // the small ones is.
    let got = suggest_small(std::slice::from_ref(&pull), &[("face_pull", 4)], 24);
    assert!(got.reason.first_lift_recovering.is_none());
    assert!(got.reason.due_at_ms <= 1_000_000_000_000);

    // Both of these rule their own day out.
    assert_eq!(day(&[("pull_up", 4)]).template_id, "push");
    assert_eq!(day(&[("bench_press", 4)]).template_id, "pull");
    for (only, done) in [(pull, "pull_up"), (push, "bench_press")] {
        let got = suggest_small(&[only], &[(done, 4)], 24);
        let waiting = got.reason.first_lift_recovering.expect("says so");
        assert_eq!(waiting.hours_remaining, 24, "{}", waiting.key);
        assert_eq!(got.reason.due_at_ms, 1_000_000_000_000 + 24 * 3_600_000);
    }
}
