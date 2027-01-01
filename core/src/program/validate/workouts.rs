//! Schemes, workouts and their groups, and phases.

use super::*;

/// Phases: ids unique, weeks and scale in range, settings sound, and
/// lifts the program has.
pub(super) fn check_phases(p: &Program, c: &mut Checker) {
    if p.phases.len() > MAX_PHASES {
        c.err("phases", format!("more than {MAX_PHASES}"));
    }
    let mut ids = BTreeSet::new();
    for (i, phase) in p.phases.iter().enumerate() {
        let at = format!("phases[{i}]");
        if !valid_key(&phase.id) {
            c.err(
                format!("{at}.id"),
                "lowercase letters, digits and underscores, starting with a letter",
            );
        }
        if !ids.insert(phase.id.as_str()) {
            c.err(format!("{at}.id"), format!("{:?} is used twice", phase.id));
        }
        if phase.name.trim().is_empty() || phase.name.chars().count() > 30 {
            c.err(format!("{at}.name"), "1 to 30 characters");
        }
        c.int(&format!("{at}.weeks"), phase.weeks.into(), 1, 26);
        c.above(&format!("{at}.scale"), phase.scale, 0.0, 1.0);
        check_settings(p, &format!("{at}.settings"), &phase.settings, c);
        check_lifts(p, &format!("{at}.lifts"), &phase.lifts, c);
    }
}

/// A scheme settings may name: one the program defines, or
/// `straight`, which needn't be written.
pub(super) fn scheme_known(p: &Program, name: &str) -> bool {
    name == STRAIGHT || p.schemes.contains_key(name)
}

/// Each scheme lays out sets a person can do: a main set first (a drop or
/// a mini follows one), at most one `rest` step and only for main sets,
/// numbers in range, and not more sets than a lift takes.
pub(super) fn check_schemes(p: &Program, c: &mut Checker) {
    // Those a workout's kept changes made are counted apart.
    let made = p.schemes.values().filter(|s| !s.like.is_empty()).count();
    if p.schemes.len() - made > 50 {
        c.err("schemes", "at most 50");
    }
    if made > 1000 {
        c.err("schemes", "at most 1000 versions of others (`like`)");
    }
    for (name, scheme) in &p.schemes {
        let at = format!("schemes.{name}");
        if !valid_key(name) {
            c.err(&at, "a name is lowercase letters, digits and underscores");
        }
        if scheme.steps.is_empty() || scheme.steps.len() > 20 {
            c.err(format!("{at}.steps"), "1 to 20 steps");
        }
        // `straight` is identical sets by name: anything else is another
        // scheme and needs its own.
        if name == STRAIGHT
            && !matches!(
                scheme.steps.as_slice(),
                [step] if step.role == Role::Working
                    && step.count.is_rest()
                    && step.reps.is_none()
                    && step.fraction == 1.0
                    && step.rest_seconds.is_none()
                    && step.every_seconds.is_none()
                    && step.on_miss.is_none()
                    && step.measure.is_none()
                    && step.rep_seconds.is_none()
                    && step.style.is_none()
            )
        {
            c.err(
                &at,
                "straight is the rule's sets, identical: give a different shape its own name",
            );
        }
        if !scheme.like.is_empty() {
            let root = p.schemes.get(&scheme.like);
            if scheme.like == *name || root.is_some_and(|r| !r.like.is_empty()) {
                c.err(
                    format!("{at}.like"),
                    "the scheme it was made from: another one, with no `like` of its own",
                );
            }
        }
        if scheme.steps.first().is_some_and(|s| !s.role.is_main()) {
            c.err(
                format!("{at}.steps[0].role"),
                "the first step is a main set (working, top, backoff or amrap): a drop or a mini follows one",
            );
        }
        let mut rests = 0;
        let mut numbered = 0;
        for (i, step) in scheme.steps.iter().enumerate() {
            let s = format!("{at}.steps[{i}]");
            match &step.count {
                StepCount::Sets(n) => {
                    c.int(&format!("{s}.count"), (*n).into(), 0, 20);
                    numbered += (*n).max(0);
                }
                StepCount::Word(w) if w == "rest" => {
                    rests += 1;
                    if !step.role.is_main() {
                        c.err(
                            format!("{s}.count"),
                            "only a main step (working, top, backoff or amrap) takes the rest of the sets",
                        );
                    }
                }
                StepCount::Word(w) => {
                    c.err(
                        format!("{s}.count"),
                        format!("{w:?}: a number of sets, or \"rest\""),
                    );
                }
            }
            if let Some(r) = step.reps {
                c.int(&format!("{s}.reps"), r.into(), 1, 600);
            }
            if step.role == Role::Drop {
                c.above(&format!("{s}.fraction"), step.fraction, 0.0, 0.99);
            } else {
                c.above(&format!("{s}.fraction"), step.fraction, 0.0, 1.5);
            }
            if let Some(r) = step.rest_seconds {
                c.int(&format!("{s}.rest_seconds"), r.into(), 0, 1800);
            }
            if let Some(e) = step.every_seconds {
                c.int(&format!("{s}.every_seconds"), e.into(), 10, 600);
            }
            if let Some(pace) = step.rep_seconds {
                check_pace(&format!("{s}.rep_seconds"), pace, c);
            }
            if step.measure.is_some_and(|m| m != Measure::Reps)
                && (step.rep_seconds.is_some_and(|p| p > 0.0) || step.style.is_some())
            {
                c.err(&s, "a pace and a style are for sets counted in reps");
            }
            if let Some(m) = &step.on_miss {
                let at = format!("{s}.on_miss");
                if let Some(r) = m.rest_seconds {
                    c.int(&format!("{at}.rest_seconds"), r.into(), 0, 1800);
                }
                if let Some(f) = m.fraction {
                    c.above(&format!("{at}.fraction"), f, 0.0, 0.99);
                }
                if m.rest_seconds.is_none() && m.fraction.is_none() && !m.stop {
                    c.err(&at, "says nothing: give rest_seconds, fraction or stop");
                }
                if m.stop && m.fraction.is_some() {
                    c.err(
                        &at,
                        "stop drops the sets still to do: a fraction has nothing left to lighten",
                    );
                }
            }
        }
        if rests > 1 {
            c.err(
                format!("{at}.steps"),
                "at most one step takes the rest of the sets",
            );
        }
        if numbered > 30 {
            c.err(format!("{at}.steps"), "more than 30 sets");
        }
    }
}

pub(super) fn check_workouts(p: &Program, c: &mut Checker) {
    if p.workouts.len() > MAX_WORKOUTS {
        c.err("workouts", format!("more than {MAX_WORKOUTS}"));
    }
    let mut ids = BTreeSet::new();
    for (i, w) in p.workouts.iter().enumerate() {
        let at = format!("workouts[{i}]");
        if w.id.is_empty() || w.id.len() > 64 || w.id.chars().any(char::is_whitespace) {
            c.err(format!("{at}.id"), "1 to 64 characters, no spaces");
        }
        if !ids.insert(w.id.as_str()) {
            c.err(format!("{at}.id"), format!("{:?} is used twice", w.id));
        }
        if w.name.trim().is_empty() || w.name.chars().count() > 60 {
            c.err(format!("{at}.name"), "1 to 60 characters");
        }
        if w.exercises.is_empty() {
            c.err(format!("{at}.exercises"), "a workout needs an exercise");
        }
        if w.exercises.len() > 30 {
            c.err(format!("{at}.exercises"), "at most 30");
        }
        let mut seen = BTreeSet::new();
        for (j, key) in w.exercises.iter().enumerate() {
            if !p.knows(key) {
                c.missing(
                    format!("{at}.exercises[{j}]"),
                    format!("no exercise {key:?}"),
                );
            }
            if !seen.insert(key) {
                c.err(
                    format!("{at}.exercises[{j}]"),
                    format!("{key:?} is in it twice: a workout has each lift once"),
                );
            }
        }
        if w.notes.chars().count() > 1000 {
            c.err(format!("{at}.notes"), "at most 1000 characters");
        }
        let mut grouped = BTreeSet::new();
        for (g, group) in w.groups.iter().enumerate() {
            let at = format!("{at}.groups[{g}]");
            if group.exercises.len() < 2 || group.exercises.len() > 8 {
                c.err(format!("{at}.exercises"), "2 to 8 lifts");
            }
            for (j, key) in group.exercises.iter().enumerate() {
                if !w.exercises.contains(key) {
                    c.err(
                        format!("{at}.exercises[{j}]"),
                        format!("{key:?} isn't one of the workout's exercises"),
                    );
                }
                if !grouped.insert(key) {
                    c.err(
                        format!("{at}.exercises[{j}]"),
                        format!("{key:?} is in two groups (or twice in one)"),
                    );
                }
            }
            if let Some(r) = group.rest_seconds {
                c.int(&format!("{at}.rest_seconds"), r.into(), 0, 1800);
            }
        }
        if w.groups.len() > 10 {
            c.err(format!("{at}.groups"), "at most 10");
        }
        for key in w.lifts.keys() {
            if !w.exercises.contains(key) {
                c.err(
                    format!("{at}.lifts.{key}"),
                    format!("{key:?} isn't one of the workout's exercises"),
                );
            }
        }
        check_lifts(p, &format!("{at}.lifts"), &w.lifts, c);
        check_settings(p, &format!("{at}.settings"), &w.settings, c);
    }
    if !p.workouts.is_empty() && !p.workouts.iter().any(|w| w.rotation) {
        c.warn(
            "workouts",
            "nothing is in rotation, so Home suggests nothing",
        );
    }
}
