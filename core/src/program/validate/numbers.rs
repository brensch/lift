//! The numbers the planner reads, each in range.

use super::*;

pub(super) fn check_numbers(p: &Program, c: &mut Checker) {
    c.int("transition_seconds", p.transition_seconds.into(), 0, 300);
    c.num("volume.partial_credit", p.volume.partial_credit, 0.0, 1.0);
    let e = &p.estimate;
    c.above("estimate.divisor", e.divisor, 0.0, 1000.0);
    c.num("estimate.reserve_when_hit", e.reserve_when_hit, 0.0, 10.0);
    c.num("estimate.fatigue_per_set", e.fatigue_per_set, 0.0, 10.0);
    for (i, t) in p.time_off.iter().enumerate() {
        c.int(&format!("time_off[{i}].days"), t.days, 1, 3650);
        c.above(&format!("time_off[{i}].factor"), t.factor, 0.0, 1.0);
    }
    c.int("override_sets", p.override_sets.into(), 1, 20);
    let k = &p.costs;
    c.above("costs.set_seconds", k.set_seconds, 0.0, 3600.0);
    c.num("costs.warmup_seconds", k.warmup_seconds, 0.0, 3600.0);
    c.num("costs.between_seconds", k.between_seconds, 0.0, 3600.0);
    c.int("costs.learn_window_days", k.learn_window_days, 1, 365);
    c.int("costs.learn_samples", k.learn_samples as i64, 1, 1000);
    c.num(
        "costs.learn_min_set_seconds",
        k.learn_min_set_seconds,
        0.0,
        600.0,
    );
    c.num(
        "costs.learn_min_gap_seconds",
        k.learn_min_gap_seconds,
        0.0,
        600.0,
    );
    let w = &p.warmups;
    if w.ladder.len() > 10 {
        c.err("warmups.ladder", "at most 10 steps");
    }
    let mut last = 0.0;
    for (i, step) in w.ladder.iter().enumerate() {
        c.above(
            &format!("warmups.ladder[{i}].fraction"),
            step.fraction,
            0.0,
            0.99,
        );
        if step.fraction <= last {
            c.err(
                format!("warmups.ladder[{i}].fraction"),
                "each step heavier than the one before",
            );
        }
        last = step.fraction;
        c.int(
            &format!("warmups.ladder[{i}].reps"),
            step.reps.into(),
            1,
            30,
        );
    }
    c.int("warmups.rest_seconds", w.rest_seconds.into(), 0, 600);
    let r = &p.calibration;
    c.int("calibration.reps", r.reps.into(), 1, 30);
    c.int("calibration.rest_seconds", r.rest_seconds.into(), 0, 900);
    c.above("calibration.start_fraction", r.start_fraction, 0.0, 1.0);
    c.above("calibration.rung_factor", r.rung_factor, 1.0, 2.0);
    c.int("calibration.max_rungs", r.max_rungs as i64, 1, 12);
    c.num("calibration.five_plus_factor", r.five_plus_factor, 1.0, 2.0);
    c.int(
        "calibration.too_heavy_reps",
        r.too_heavy_reps.into(),
        0,
        r.reps.into(),
    );
    c.above("calibration.step_down", r.step_down, 0.0, 0.99);
    for (figure, lifts) in &r.typical_start_lb {
        if !matches!(figure.as_str(), "m" | "f") {
            c.err(
                format!("calibration.typical_start_lb.{figure}"),
                "a body figure is m or f",
            );
        }
        for (exercise, lb) in lifts {
            c.num(
                &format!("calibration.typical_start_lb.{figure}.{exercise}"),
                *lb,
                0.0,
                2000.0,
            );
        }
    }
    c.above(
        "calibration.max_jump_fraction",
        r.max_jump_fraction,
        0.0,
        10.0,
    );
    c.num(
        "calibration.reserve_zero_to_one",
        r.reserve_zero_to_one,
        0.0,
        20.0,
    );
    c.num(
        "calibration.reserve_two_to_four",
        r.reserve_two_to_four,
        0.0,
        20.0,
    );
    c.num(
        "calibration.reserve_five_plus",
        r.reserve_five_plus,
        0.0,
        20.0,
    );
    let v = &p.volume;
    c.int("volume.window_days", v.window_days, 1, 28);
    c.int("volume.target_low", v.target_low.into(), 0, 100);
    c.int("volume.target_high", v.target_high.into(), 0, 100);
    if v.target_high < v.target_low {
        c.err("volume.target_high", "under target_low");
    }
    c.above("volume.tie_fraction", v.tie_fraction, 0.0, 1.0);
    for (day, id) in &p.schedule {
        let at = format!("schedule.{}", weekday_name(*day));
        if p.workout(id).is_none() {
            c.err(at, format!("{id:?} is not one of the workouts"));
        }
    }
    match p.next {
        Next::Schedule if p.schedule.is_empty() => c.err(
            "next",
            "schedule picks by `schedule`, which names no days: give it some, e.g. {\"mon\": \"upper_a\"}",
        ),
        Next::Volume | Next::Sequence if !p.schedule.is_empty() => c.warn(
            "schedule",
            "only `next: schedule` reads it; Home ignores it otherwise",
        ),
        _ => {}
    }
    c.int("recovery.default_hours", p.recovery.default_hours, 0, 240);
    c.int("rest_hours", p.rest_hours, 0, 336);
    c.num("recovery.min_credit", p.recovery.min_credit, 0.0, 1.0);
    c.above(
        "rotation_check.sets_per_lift",
        p.rotation_check.sets_per_lift,
        0.0,
        20.0,
    );
    c.above(
        "rotation_check.overlap_fraction",
        p.rotation_check.overlap_fraction,
        0.0,
        1.0,
    );
    c.int(
        "end_of_exercise_rest_seconds",
        p.end_of_exercise_rest_seconds,
        0,
        600,
    );
    let eq = &p.equipment;
    for (name, loading, loaded) in [
        ("barbell", &eq.barbell, true),
        ("dumbbell", &eq.dumbbell, true),
        ("machine", &eq.machine, true),
        ("cable", &eq.cable, true),
        ("bodyweight", &eq.bodyweight, false),
    ] {
        let at = format!("equipment.{name}");
        for (unit, step) in [("lb", loading.step.lb), ("kg", loading.step.kg)] {
            if loaded {
                c.above(&format!("{at}.step.{unit}"), step, 0.0, 100.0);
            } else {
                c.num(&format!("{at}.step.{unit}"), step, 0.0, 100.0);
            }
        }
        if let Some(opener) = loading.opener {
            c.num(&format!("{at}.opener.lb"), opener.lb, 0.0, 1000.0);
            c.num(&format!("{at}.opener.kg"), opener.kg, 0.0, 500.0);
        }
    }
    let plates = &eq.plates;
    c.above("equipment.plates.bar.lb", plates.bar.lb, 0.0, 200.0);
    c.above("equipment.plates.bar.kg", plates.bar.kg, 0.0, 100.0);
    for (unit, list) in [("lb", &plates.lb), ("kg", &plates.kg)] {
        let at = format!("equipment.plates.{unit}");
        if list.is_empty() || list.len() > 15 {
            c.err(&at, "1 to 15 plates");
        }
        for (i, plate) in list.iter().enumerate() {
            c.above(&format!("{at}[{i}]"), *plate, 0.0, 100.0);
            if i > 0 && *plate >= list[i - 1] {
                c.err(format!("{at}[{i}]"), "plates go heaviest first, each once");
            }
        }
    }
}

fn weekday_name(d: Weekday) -> String {
    serde_json::to_value(d)
        .ok()
        .and_then(|v| v.as_str().map(str::to_string))
        .unwrap_or_default()
}
