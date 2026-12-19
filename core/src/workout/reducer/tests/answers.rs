//! "How many more could you have done?": what each answer, and a specific
//! jump, makes of the ramp.

use super::ramp::*;
use super::*;

// ── How many more could you have done? ──────────────────────────────────

pub(super) fn answer(active: &mut WorkoutRecord, set_id: &str, reps_left: RepsLeft) {
    send_answer(active, set_id, reps_left, 0.0, AppWeightUnit::Lb);
}

/// A specific jump of `jump_lb` for the next rung.
fn jump(active: &mut WorkoutRecord, set_id: &str, jump_lb: f32, unit: AppWeightUnit) {
    send_answer(active, set_id, RepsLeft::Unspecified, jump_lb, unit);
}

fn send_answer(
    active: &mut WorkoutRecord,
    set_id: &str,
    reps_left: RepsLeft,
    jump_lb: f32,
    unit: AppWeightUnit,
) {
    apply_answer_rung_to_active(
        active,
        &RungAnswered {
            workout_id: "w1".to_string(),
            proposed_set_id: set_id.to_string(),
            reps_left: reps_left as i32,
            jump_lb,
        },
        unit,
        3_000,
    );
}

/// A specific jump: the next rung is the rung plus it, snapped to
/// what loads, still a rung, logged as a calibration step.
#[test]
fn a_jump_climbs_by_it_and_the_ramp_goes_on() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    jump(&mut active, "c1", 37.0, AppWeightUnit::Lb);
    assert_eq!(squat_plan(&active), vec![(135.0, true)], "137 loads as 135");
    assert_eq!(
        causes(&active),
        vec![(WeightChangeCause::CalibrationStep, 100.0, 135.0)]
    );
    assert_eq!(rung_question(&active), None, "answered");
    let done = &active.completed_sets[0];
    assert_eq!((done.jump_lb, done.reps_left), (37.0, 0));
    // The ramp goes on: the jumped rung asks in turn.
    let rung2 = squat_sets(&active)[1].id.clone();
    complete(&mut active, &rung2, 5, 2_200);
    assert_eq!(rung_question(&active).as_deref(), Some(rung2.as_str()));
    answer(&mut active, &rung2, RepsLeft::FivePlus);
    assert!(squat_plan(&active)[1].1, "a third rung");

    // Too small to load: still one step up.
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    jump(&mut active, "c1", 1.0, AppWeightUnit::Lb);
    assert_eq!(squat_plan(&active), vec![(105.0, true)]);
}

/// In kilograms the jump lands on kilogram plates.
#[test]
fn a_jump_in_kilograms_snaps_to_kilogram_plates() {
    use crate::weight_units::kg_to_pounds;
    let rung = kg_to_pounds(60.0);
    let mut active = ramp_workout(rung);
    complete(&mut active, "c1", 5, 2_000);
    jump(&mut active, "c1", kg_to_pounds(7.0), AppWeightUnit::Kg);
    let next = squat_plan(&active);
    assert_eq!(next.len(), 1);
    assert!(next[0].1);
    assert!(
        (next[0].0 - kg_to_pounds(67.5)).abs() < 0.01,
        "67 kg loads as 67.5: {}",
        next[0].0
    );
}

/// Exactly one of a range and a jump, and a jump in range: anything
/// else is ignored, as is a jump to a question no longer open.
#[test]
fn a_bad_or_stale_jump_is_a_no_op() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    let before = active.clone();
    let lb = AppWeightUnit::Lb;
    send_answer(&mut active, "c1", RepsLeft::FivePlus, 20.0, lb);
    assert_eq!(active, before, "both");
    send_answer(&mut active, "c1", RepsLeft::Unspecified, 0.0, lb);
    assert_eq!(active, before, "neither");
    for bad in [-10.0, 200.5, f32::NAN, f32::INFINITY] {
        jump(&mut active, "c1", bad, lb);
        assert_eq!(active, before, "out of range: {bad}");
    }
    jump(&mut active, "c1", 200.0, lb);
    assert_eq!(
        squat_plan(&active),
        vec![(300.0, true)],
        "twice the rung is fine"
    );

    // Answered already, by a range or a jump: a jump is ignored.
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::TwoToFour);
    let answered = active.clone();
    jump(&mut active, "c1", 50.0, lb);
    assert_eq!(active, answered, "answered by a range");
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    jump(&mut active, "c1", 50.0, lb);
    let jumped = active.clone();
    jump(&mut active, "c1", 20.0, lb);
    answer(&mut active, "c1", RepsLeft::ZeroToOne);
    assert_eq!(active, jumped, "answered by a jump");

    // The next rung started: too late.
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let rung2 = squat_sets(&active)[1].id.clone();
    start(&mut active, &rung2, 2_100);
    let before = active.clone();
    jump(&mut active, "c1", 50.0, lb);
    assert_eq!(active, before, "something is being lifted");
}

/// A jumped rung corrected to a miss drops the jump, and settles as a
/// miss.
#[test]
fn a_jumped_rung_corrected_to_a_miss_drops_its_jump() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    jump(&mut active, "c1", 50.0, AppWeightUnit::Lb);
    let done = done_id(&active, "c1");
    edit(&mut active, &done, 4, 100.0);
    assert_eq!(active.completed_sets[0].jump_lb, 0.0);
    let max = Program::builtin()
        .estimate
        .shown_max(100.0, 4, 0.0, 1, false);
    assert_eq!(squat_plan(&active), settled_at(max));
}

/// The working sets a squat max gives this ramp's decision.
fn settled_at(max: f32) -> Vec<(f32, bool)> {
    let (weight, _) = Program::builtin().choose(
        "squat",
        max,
        None,
        crate::plan::Shape {
            sets: 3,
            rep_low: 5,
            rep_high: 8,
        },
        AppWeightUnit::Lb,
    );
    vec![(weight, false); 3]
}

#[test]
fn a_full_rung_asks_and_a_short_one_does_not() {
    let mut active = ramp_workout(100.0);
    assert_eq!(rung_question(&active), None, "nothing done yet");
    complete(&mut active, "c1", 5, 2_000);
    assert_eq!(rung_question(&active).as_deref(), Some("c1"));
    assert_eq!(
        get_workout_response_from_active(&active, 2_010).rung_question_set_id,
        "c1"
    );

    let mut short = ramp_workout(100.0);
    complete(&mut short, "c1", 4, 2_000);
    assert_eq!(rung_question(&short), None, "a miss settles, no question");

    let mut working = active_with(vec![proposed("s1", 0, false), proposed("s2", 1, false)]);
    complete(&mut working, "s1", 5, 2_000);
    assert_eq!(rung_question(&working), None, "a working set never asks");
}

/// Just right: the ramp ends at that set and the working sets go at the
/// weight just lifted, whatever it is and in either unit.
#[test]
fn just_right_settles_the_ramp_at_the_weight_lifted() {
    use crate::weight_units::kg_to_pounds;
    let lb = (9..=100).map(|n| (n as f32 * 5.0, AppWeightUnit::Lb));
    let kg = (8..=100).map(|n| (kg_to_pounds(n as f32 * 2.5), AppWeightUnit::Kg));
    for (weight, unit) in lb.chain(kg) {
        let mut active = ramp_workout(weight);
        complete(&mut active, "c1", 5, 2_000);
        send_answer(&mut active, "c1", RepsLeft::JustRight, 0.0, unit);
        assert_eq!(rung_question(&active), None, "answered");
        let plan = squat_plan(&active);
        assert_eq!(plan.len(), 3, "{weight}");
        for (planned, calibration) in plan {
            assert!(
                !calibration && (planned - weight).abs() < 0.01,
                "{weight}: {planned}"
            );
        }
    }
}

/// 0–1: the ramp ends at that set, its max counting half a rep in
/// reserve, laid out as a miss's is.
#[test]
fn zero_to_one_settles_the_ramp_at_that_set() {
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::ZeroToOne);
    let max = Program::builtin()
        .estimate
        .shown_max(100.0, 5, 0.5, 1, false);
    assert_eq!(squat_plan(&active), settled_at(max));
    assert_eq!(squat_plan(&active), vec![(95.0, false); 3]);
    let done = done_id(&active, "c1");
    assert_eq!(
        squat_sets(&active)[1].id,
        uuid5(&done, 0),
        "ids from the done set, as a miss's"
    );
    assert_eq!(
        causes(&active),
        vec![(WeightChangeCause::CalibrationSettled, 100.0, 95.0)],
        "the step it took back is gone from the log"
    );
    assert_eq!(rung_question(&active), None, "answered");
    assert_eq!(
        active.completed_sets[0].reps_left,
        RepsLeft::ZeroToOne as i32
    );
}

/// 2–3 and 4+: the next rung is where the max they imply leaves a rep
/// in reserve on five, never under the usual +10%.
#[test]
fn more_left_climbs_to_one_rep_in_reserve() {
    let unit = AppWeightUnit::Lb;
    for weight in [100.0, 200.0, 450.0] {
        for (reps_left, reserve) in [(RepsLeft::TwoToFour, 3.0), (RepsLeft::FivePlus, 8.0)] {
            let mut active = ramp_workout(weight);
            complete(&mut active, "c1", 5, 2_000);
            answer(&mut active, "c1", reps_left);
            let usual =
                planning::next_calibration_weight(&Program::builtin(), "squat", weight, unit);
            let max = Program::builtin()
                .estimate
                .shown_max(weight, 5, reserve, 1, false);
            let next = squat_plan(&active);
            assert_eq!(next.len(), 1);
            assert!(next[0].1, "still a rung");
            assert!(
                next[0].0 >= usual,
                "never under +10%: {weight} {reps_left:?}"
            );
            assert!(
                next[0].0 * 1.2 <= max + 1e-3 || next[0].0 == usual,
                "a rep in reserve on five: {weight} {reps_left:?}"
            );
            assert_eq!(
                causes(&active),
                vec![(WeightChangeCause::CalibrationStep, weight, next[0].0)]
            );
        }
    }
    // 2–4 implies 1.27× the rung: a rep left at 1.06×, so +10% stands.
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::TwoToFour);
    assert_eq!(squat_plan(&active), vec![(110.0, true)]);
    // 5+ implies 1.43×: a rep left at about 1.19×, well past +10%.
    let mut active = ramp_workout(200.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    assert_eq!(
        planning::next_calibration_weight(&Program::builtin(), "squat", 200.0, unit),
        220.0
    );
    assert_eq!(squat_plan(&active), vec![(235.0, true)]);
}

#[test]
fn a_full_rung_waits_for_its_answer_then_climbs() {
    let mut active = ramp_workout(450.0);
    complete(&mut active, "c1", 5, 2_000);
    // Nothing loads into the workout until the rung is answered.
    assert_eq!(squat_plan(&active), vec![], "the rung waits for its answer");
    answer(&mut active, "c1", RepsLeft::FivePlus);
    assert_eq!(
        squat_plan(&active),
        vec![(535.0, true)],
        "easy climbs bigger"
    );
}

/// An answered rung, then a miss on the rung after it: the miss
/// settles the ramp as ever.
#[test]
fn a_miss_after_an_answer_still_settles_it() {
    let mut active = ramp_workout(450.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let (rung2, weight) = {
        let set = &squat_sets(&active)[1];
        (set.id.clone(), set.target_weight)
    };
    complete(&mut active, &rung2, 4, 2_200);
    let max = Program::builtin()
        .estimate
        .shown_max(weight, 4, 0.0, 1, false);
    assert_eq!(squat_plan(&active)[1..], settled_at(max)[..]);
    assert_eq!(rung_question(&active), None);
}

/// The question passed over, another lift's set started or done: the usual
/// next rung stands, so the lift can still be finished. Its reps corrected
/// later settle it again, never back to waiting.
#[test]
fn an_unanswered_rung_goes_on_as_usual() {
    let usual = {
        let mut active = ramp_workout(100.0);
        complete(&mut active, "c1", 5, 2_000);
        assert_eq!(squat_plan(&active), vec![], "waiting on the answer");
        complete(&mut active, "b1", 5, 2_100);
        squat_plan(&active)
    };
    assert!(
        usual.len() == 1 && usual[0].1 && usual[0].0 > 100.0,
        "one rung up"
    );

    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    start(&mut active, "b1", 2_100);
    assert_eq!(squat_plan(&active), usual, "started, the same as done");
    assert_eq!(rung_question(&active), None);
    complete(&mut active, "b1", 5, 2_200);
    assert_eq!(squat_plan(&active), usual, "once only");
    assert_eq!(
        causes(&active),
        vec![(WeightChangeCause::CalibrationStep, 100.0, usual[0].0)]
    );
    let rung2 = squat_sets(&active)[1].id.clone();
    complete(&mut active, &rung2, 5, 2_300);
    assert_eq!(rung_question(&active).as_deref(), Some(rung2.as_str()));
}

/// An answer only counts on the open question: not twice, not to a set
/// before the latest, not once something is lifted, not on a miss.
#[test]
fn a_stale_answer_is_a_no_op() {
    // Answered already: the second answer changes nothing.
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::ZeroToOne);
    let settled = active.clone();
    answer(&mut active, "c1", RepsLeft::FivePlus);
    assert_eq!(active, settled, "the ramp settled: ignored");

    // A rung after it done: the first rung's question is gone.
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let rung2 = squat_sets(&active)[1].id.clone();
    complete(&mut active, &rung2, 5, 2_200);
    let before = active.clone();
    answer(&mut active, "c1", RepsLeft::ZeroToOne);
    assert_eq!(active, before, "not the latest rung");
    answer(&mut active, &rung2, RepsLeft::Unspecified);
    assert_eq!(active, before, "no answer");
    answer(&mut active, "nope", RepsLeft::ZeroToOne);
    assert_eq!(active, before, "an unknown set");

    // The next rung started: the weight is on the bar.
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let rung2 = squat_sets(&active)[1].id.clone();
    start(&mut active, &rung2, 2_100);
    assert_eq!(rung_question(&active), None);
    let before = active.clone();
    answer(&mut active, "c1", RepsLeft::ZeroToOne);
    assert_eq!(active, before, "something is being lifted");

    // Another lift's set done after it.
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 5, 2_000);
    complete(&mut active, "b1", 5, 2_100);
    let before = active.clone();
    answer(&mut active, "c1", RepsLeft::ZeroToOne);
    assert_eq!(active, before, "not the latest set");

    // A miss: it ran to failure, nothing to ask.
    let mut active = ramp_workout(100.0);
    complete(&mut active, "c1", 4, 2_000);
    let before = active.clone();
    answer(&mut active, "c1", RepsLeft::FivePlus);
    assert_eq!(active, before, "a miss");
}

/// The sixth rung asks like any other; answering it settles the ramp.
#[test]
fn the_sixth_rung_asks_before_settling() {
    let mut active = ramp_workout(100.0);
    let mut at = 2_000;
    fn next_rung(active: &WorkoutRecord) -> String {
        squat_sets(active)
            .into_iter()
            .find(|s| {
                s.calibration
                    && !active
                        .completed_sets
                        .iter()
                        .any(|c| c.proposed_set_id == s.id)
            })
            .unwrap()
            .id
            .clone()
    }
    for _ in 0..Program::builtin().calibration.max_rungs - 1 {
        let rung = next_rung(&active);
        complete(&mut active, &rung, 5, at);
        answer(&mut active, &rung, RepsLeft::FivePlus);
        at += 200;
    }
    let sixth = next_rung(&active);
    complete(&mut active, &sixth, 5, at);
    assert_eq!(
        rung_question(&active).as_deref(),
        Some(sixth.as_str()),
        "the last rung asks too"
    );
    answer(&mut active, &sixth, RepsLeft::FivePlus);
    assert_eq!(rung_question(&active), None, "answered, and settled");
}

/// A rung answered, then corrected to a miss: the answer goes with it.
#[test]
fn a_rung_corrected_to_a_miss_drops_its_answer() {
    let mut active = ramp_workout(450.0);
    complete(&mut active, "c1", 5, 2_000);
    answer(&mut active, "c1", RepsLeft::FivePlus);
    let done = done_id(&active, "c1");
    edit(&mut active, &done, 4, 450.0);
    assert_eq!(
        active.completed_sets[0].reps_left,
        RepsLeft::Unspecified as i32
    );
    edit(&mut active, &done, 5, 450.0);
    assert_eq!(squat_plan(&active), vec![], "waits for its answer again");
    assert_eq!(rung_question(&active).as_deref(), Some("c1"), "asks again");
}
