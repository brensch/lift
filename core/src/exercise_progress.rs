//! What one session says about a lift: every working set and calibration
//! rung done, in the order done, whether the session ran its course, and
//! whether a miss was rushed.
//! The plan's walk (`crate::plan`) reads these and nothing else from
//! history.
//!
//! Warmups, cancelled sets and sets never finished say nothing about the
//! user's strength and are left out. Each set is judged against the target
//! stamped on it, so a session changed mid-way is judged by what was
//! attempted.

use crate::history::{workout_time, WorkoutRecord};
use crate::pb::{CompletedSet, LiftAnswer, ProposedSet, SetRole};
use crate::program::Program;
use crate::progress::is_done;

/// One set as lifted.
#[derive(Clone, Debug, PartialEq)]
pub struct SetDone<'r> {
    pub set_id: &'r str,
    pub weight: f32, // lb
    /// The working weight that stands for: a set laid out at more than the
    /// lift's own weight is that share of it, any other is the weight.
    pub whole: f32,
    /// The lift's weight it was planned from, over or under it: what the lift
    /// goes on from. Its own weight when it wasn't planned as a share.
    pub planned_from: f32,
    /// How much of the lift's weight it was planned at.
    pub share: f32,
    /// Its weight was set for it alone (`ProposedSet::own_weight`).
    pub own_weight: bool,
    /// The weight it was planned at.
    pub asked: f32,
    pub reps: i32,
    /// The reps it was planned for.
    pub target: i32,
    /// Every target rep done.
    pub hit: bool,
    /// The answer to "how many more could you have done?" (`RepsLeft`), a
    /// rung's, or a working set's from before 26.51.8; unspecified when
    /// unanswered or not asked.
    pub reps_left: i32,
    /// As many as you can: `target` was the minimum.
    pub amrap: bool,
    /// Paced, or one and a quarter reps: harder than its reps say. It can
    /// show a max is higher, never that it is lower.
    pub harder: bool,
}

/// The way a lift was done: its progression, rep range and set layout. A
/// lift progresses from its last session done the same way. History
/// brought in without a plan has no progression: it counts for any way its
/// reps fit.
#[derive(Clone, Debug, PartialEq, Eq, Hash, Default)]
pub struct Track<'r> {
    pub progression: &'r str,
    pub rep_low: i32,
    pub rep_high: i32,
    /// "" for straight sets.
    pub scheme: &'r str,
}

impl<'r> Track<'r> {
    /// The way a lift is done by `progression` (its kind) over `rep_low` to
    /// `rep_high` in layout `scheme`, as its settings or a decision say it.
    /// Rules that plan at one number of reps (the low end) count that one;
    /// a cycle's and a formula's reps are their own, and don't count.
    pub fn new(progression: &'r str, rep_low: i32, rep_high: i32, scheme: &'r str) -> Self {
        let (rep_low, rep_high) = match progression {
            "fixed" | "linear" | "percent_of_max" => (rep_low, rep_low),
            "cycle" | "formula" => (0, 0),
            _ => (rep_low, rep_high),
        };
        Self {
            progression,
            rep_low,
            rep_high,
            scheme: if scheme == crate::program::STRAIGHT {
                ""
            } else {
                scheme
            },
        }
    }

    /// A session done this way counts for `way`: the same way, or one
    /// brought in without a plan whose reps fit it.
    pub fn counts_for(&self, way: &Track, program: &Program) -> bool {
        let same_scheme = || {
            self.scheme == way.scheme
                || program.scheme_root(self.scheme) == program.scheme_root(way.scheme)
        };
        if !self.progression.is_empty() {
            return self.progression == way.progression
                && (self.rep_low, self.rep_high) == (way.rep_low, way.rep_high)
                && same_scheme();
        }
        let any_reps = way.rep_low == 0 && way.rep_high == 0;
        (any_reps || (way.rep_low..=way.rep_high).contains(&self.rep_low)) && same_scheme()
    }
}

impl SetDone<'_> {
    /// Lifted at the weight it was planned at.
    pub fn as_planned(&self) -> bool {
        (self.weight - self.asked).abs() < 0.05
    }
}

/// One session of one lift.
#[derive(Clone, Debug, PartialEq)]
pub struct SessionOutcome<'r> {
    pub workout_id: &'r str,
    pub started_at_ms: i64,
    /// When it happened: the workout's end.
    pub at_ms: i64,
    /// The working sets judged, in the order done.
    pub sets: Vec<SetDone<'r>>,
    /// The calibration rungs done, in the order done.
    pub rungs: Vec<SetDone<'r>>,
    /// The session did not run its course: a working set of this lift was
    /// left undone (the lift removed, or the workout ended first).
    pub stopped_early: bool,
    /// A working set was missed before the previous set's rest was over:
    /// excused, not a real miss. The set is left out of `sets`.
    pub rushed: bool,
    /// The working sets planned for it, done or not: the decision's when
    /// the workout recorded one.
    pub planned_sets: i32,
    /// The way it was planned; history brought in without a decision has
    /// only the reps it targeted.
    pub track: Track<'r>,
    /// The phase's scale it was planned at (1 outside phases): below 1, a
    /// deload, which moves neither the max nor the track.
    pub scale: f32,
    /// Planned as a percent of the max: the share of the max it asked.
    pub percent: Option<f32>,
    /// How the person said it went; no answer is perfect.
    pub answer: LiftAnswer,
    /// How many steps of its progression that answer moves it after every
    /// rep hit, as the programme said when it was planned; 1 when the
    /// programme didn't ask.
    pub steps: i32,
    /// The reps its rule planned: 0 without a decision.
    pub planned_reps: i32,
    /// The reps its scheme gives sets of their own.
    pub own_reps: Vec<i32>,
    /// Every set was lifted at its share of one weight of the lift's: none
    /// was made lighter or heavier part-way.
    pub as_laid: bool,
    /// The weight a kept change said the lift goes on from.
    pub said_weight: Option<f32>,
    /// The most rungs its ramp could have (`calibration.max_rungs`), by the
    /// rules it was done under.
    pub max_rungs: usize,
}

impl<'r> SessionOutcome<'r> {
    /// Every working set done, every rep hit (none of it rushed).
    pub fn all_hit(&self) -> bool {
        !self.stopped_early
            && !self.rushed
            && !self.sets.is_empty()
            && self.sets.iter().all(|s| s.hit)
    }

    /// It was done the way `way` says: planned so, or, when every set was
    /// asked for at reps its plan doesn't have, at reps `way` has.
    pub fn counts_for(&self, way: &Track, program: &Program) -> bool {
        let mut done = self.track.clone();
        if let Some(reps) = self.asked_reps() {
            (done.rep_low, done.rep_high) = (way.rep_low, way.rep_high);
            // Missed, they were too many for the weight: the max says the one
            // for them.
            if !(way.rep_low..=way.rep_high).contains(&reps) || !self.all_hit() {
                return false;
            }
        }
        done.counts_for(way, program)
    }

    /// The sets the lift goes on from: not those given a weight of their own,
    /// while there is another.
    pub fn lift_sets(&self) -> impl Iterator<Item = &SetDone<'r>> + Clone {
        let all_own = self.sets.iter().all(|s| s.own_weight);
        self.sets.iter().filter(move |s| all_own || !s.own_weight)
    }

    /// The weight the lift goes on from: the one a kept change said, or what
    /// its own sets say, those at all of its weight before any that are a
    /// share of it. A set lifted at another weight than planned speaks for
    /// itself; one kept at its own, for as much more or less of what was said.
    pub fn goes_on_from(&self) -> Option<f32> {
        let whole = |s: &&SetDone| s.share == 1.0;
        let heaviest = |sets: &mut dyn Iterator<Item = f32>| sets.reduce(f32::max);
        if let Some(said) = self.said_weight {
            let speaks = |s: &SetDone| match s.as_planned() {
                true => said,
                false if s.own_weight && s.asked > 0.0 => said * s.weight / s.asked,
                false => s.weight,
            };
            let sets = || self.sets.iter().filter(whole);
            return heaviest(&mut sets().filter(|s| !s.own_weight).map(speaks))
                .or_else(|| heaviest(&mut sets().map(speaks)))
                .or(Some(said));
        }
        let sets = || self.lift_sets();
        heaviest(&mut sets().filter(whole).map(|s| s.weight))
            .or_else(|| heaviest(&mut sets().filter(|s| s.share > 1.0).map(|s| s.whole)))
            .or_else(|| heaviest(&mut sets().map(|s| s.planned_from)))
    }

    /// Its heaviest sets were made lighter for that day alone, and the others
    /// left: it says nothing against the lift's weight, but nothing for more.
    pub fn eased(&self) -> bool {
        let most = self.sets.iter().map(|s| s.share).fold(0.0, f32::max);
        let mut top = self.sets.iter().filter(|s| s.share == most);
        self.said_weight.is_none()
            && self.sets.iter().any(|s| !s.own_weight)
            && self
                .goes_on_from()
                .is_some_and(|w| top.all(|s| s.own_weight && s.weight < w * s.share - 0.05))
    }

    /// The reps the person asked for in place of the plan's, when no set
    /// kept the plan's and they are outside its range.
    fn asked_reps(&self) -> Option<i32> {
        let track = &self.track;
        let ranged = self.planned_reps > 0 && track.rep_low > 0;
        let first = self.sets.first().filter(|_| ranged)?.target;
        let planned = |s: &SetDone| {
            s.target == self.planned_reps
                || self.own_reps.contains(&s.target)
                || (track.rep_low..=track.rep_high).contains(&s.target)
        };
        (!self.sets.iter().any(planned)).then_some(first)
    }

    /// The reps the next plan goes on from: its rule's, or the ones its
    /// heaviest sets were asked for today. Never a set's own.
    pub fn rule_reps(&self, heaviest: &SetDone) -> i32 {
        let mut top = self
            .sets
            .iter()
            .filter(|s| (s.weight - heaviest.weight).abs() < 0.05);
        let as_planned = self.planned_reps > 0
            && (top.clone().any(|s| s.target == self.planned_reps)
                || top.all(|s| self.own_reps.contains(&s.target)));
        if as_planned {
            self.planned_reps
        } else {
            heaviest.target
        }
    }

    /// The max holds: the session stopped early, or a miss was rushed.
    pub fn excused(&self) -> bool {
        self.stopped_early || self.rushed
    }

    /// It says nothing about strength, only that the lift was done: planned
    /// in a deload, or every set counted another way than the lift
    /// (`ProposedSet::off_measure`).
    pub fn says_nothing(&self) -> bool {
        self.scale < 1.0 || (self.sets.is_empty() && self.rungs.is_empty() && !self.rushed)
    }
}

/// What one workout says about the lift `exercise`: none with nothing of it
/// done (no working set and no rung).
pub fn session_outcome<'r>(
    record: &'r WorkoutRecord,
    exercise: &str,
) -> Option<SessionOutcome<'r>> {
    // Drops and minis go to failure by design: they don't judge the session
    // or move the max.
    let counts = |s: &&ProposedSet| !(s.warmup || s.is_partial()) && s.exercise == exercise;
    let sets: Vec<&ProposedSet> = record.proposed_sets.iter().filter(counts).collect();
    let mut done: Vec<(&CompletedSet, &ProposedSet)> = record
        .completed_sets
        .iter()
        .filter(|c| c.ended_at_ms > 0)
        .filter_map(|c| {
            // Most are of other lifts.
            sets.iter().find(|s| s.id == c.proposed_set_id)?;
            // Two sets of a workout can have one id (a ramp settled twice):
            // the later one is meant.
            let mut all = record.proposed_sets.iter().rev();
            let set = all.find(|s| s.id == c.proposed_set_id).filter(counts)?;
            Some((c, set))
        })
        .collect();
    done.sort_by_key(|(c, _)| c.ended_at_ms);
    let mut told = done.iter().filter(|(_, s)| !s.cancelled).peekable();
    let (_, first) = told.peek()?;
    let mut outcome = SessionOutcome {
        workout_id: &record.workout.id,
        started_at_ms: record.workout.started_at_ms,
        at_ms: workout_time(record),
        sets: Vec::new(),
        rungs: Vec::new(),
        stopped_early: false,
        rushed: false,
        planned_sets: 0,
        // Brought in without a plan: the reps it targeted.
        track: Track {
            rep_low: first.target_reps,
            rep_high: first.target_reps,
            ..Track::default()
        },
        scale: 1.0,
        percent: None,
        answer: LiftAnswer::Perfect,
        steps: 1,
        planned_reps: 0,
        own_reps: Vec::new(),
        as_laid: false,
        said_weight: record.lift_weight(exercise),
        max_rungs: record.program.calibration.max_rungs,
    };
    for (completed, proposed) in told {
        // Done, and that is all it says.
        if proposed.off_measure {
            continue;
        }
        let set = SetDone {
            set_id: &proposed.id,
            weight: completed.actual_weight,
            whole: whole_weight(record, proposed, completed.actual_weight),
            planned_from: planned_from(record, proposed, completed.actual_weight),
            share: share_of(proposed),
            own_weight: proposed.own_weight,
            asked: proposed.target_weight,
            reps: completed.actual_reps,
            target: proposed.target_reps,
            hit: proposed.target_reps > 0 && completed.actual_reps >= proposed.target_reps,
            reps_left: completed.reps_left,
            amrap: proposed.role == SetRole::Amrap as i32,
            harder: proposed.rep_ms > 0 || proposed.style != 0,
        };
        if proposed.calibration {
            outcome.rungs.push(set);
        } else if !set.hit && done_early(record, completed.ended_at_ms) {
            outcome.rushed = true;
        } else {
            outcome.sets.push(set);
        }
    }
    // The sets planned: the decision's, or (history brought in without
    // one) the working sets laid out.
    outcome.planned_sets = sets.iter().filter(|s| s.is_main() && !s.cancelled).count() as i32;
    for log in &record.exercise_logs {
        let Some(decision) = log.decision.as_ref().filter(|d| d.exercise == exercise) else {
            continue;
        };
        outcome.planned_sets = decision.sets;
        outcome.planned_reps = decision.reps;
        outcome.own_reps = decision
            .scheme_sets
            .iter()
            .map(|s| s.reps)
            .filter(|reps| *reps > 0 && *reps != decision.reps)
            .collect();
        outcome.track = Track::new(
            &decision.progression_kind,
            decision.rep_low,
            decision.rep_high,
            &decision.scheme,
        );
        // Unset (0) is a decision from before phases: no scale.
        outcome.scale = if decision.scale > 0.0 {
            decision.scale
        } else {
            1.0
        };
        outcome.percent = (decision.progression_kind == "percent_of_max" && decision.max > 0.0)
            .then_some(decision.weight / decision.max);
        outcome.answer = match log.answer() {
            LiftAnswer::Unspecified => LiftAnswer::Perfect,
            said => said,
        };
        outcome.steps = decision.answers.map_or(1, |steps| match outcome.answer {
            LiftAnswer::Easy => steps.easy,
            LiftAnswer::Hard => steps.hard,
            _ => steps.perfect,
        });
    }
    if let Some(mut held) = weights_held(record, exercise) {
        outcome.as_laid = held.any(|w| {
            let laid = |s: &SetDone| is_share(s.asked, s.share, w);
            let mut sets = outcome.sets.iter();
            sets.all(|s| s.as_planned() && !s.own_weight && laid(s))
        });
    }
    // A working set never done: the lift was removed or the workout ended
    // first.
    outcome.stopped_early = sets
        .iter()
        .any(|s| s.is_judged() && !is_done(&s.id, &record.completed_sets));
    Some(outcome)
}

/// The working weights a lift was planned at through the workout: its
/// decision's, then each it was moved to. None without a decision.
fn weights_held<'r>(
    record: &'r WorkoutRecord,
    exercise: &str,
) -> Option<impl Iterator<Item = f32> + 'r> {
    let mut logs = record.exercise_logs.iter().rev();
    let log = logs.find(|log| {
        log.decision
            .as_ref()
            .is_some_and(|d| d.exercise == exercise)
    })?;
    let planned = log.decision.iter().map(|d| d.weight);
    let moved = log.changes.iter().map(|c| c.after);
    Some(planned.chain(moved).chain(log.lift_weight))
}

/// How much of the lift's weight `set` is planned at; none given: all.
fn share_of(set: &ProposedSet) -> f32 {
    if set.fraction > 0.0 {
        set.fraction
    } else {
        1.0
    }
}

/// Whether a set planned at `asked` is at its `share` of `weight`, as near
/// as the plates make it.
fn is_share(asked: f32, share: f32, weight: f32) -> bool {
    let off = if share == 1.0 { 2.6 } else { 5.1 };
    (asked - weight * share).abs() < off
}

/// The working weight a set done at `weight` stands for. One planned over
/// the lift's own weight is read back as its share of it, so the share isn't
/// taken again of itself next time.
fn whole_weight(record: &WorkoutRecord, set: &ProposedSet, weight: f32) -> f32 {
    if set.fraction <= 1.0 || set.own_weight {
        return weight;
    }
    let planned = record.planned_weight(&set.exercise);
    if weight == set.target_weight && (planned * set.fraction - weight).abs() < 3.0 {
        planned
    } else {
        weight / set.fraction
    }
}

/// The lift's weight a set done at `weight` was planned from: of those it
/// had through the workout, the one the set is nearest its share of. Lifted
/// at another weight than planned, the one that would be its share.
fn planned_from(record: &WorkoutRecord, set: &ProposedSet, weight: f32) -> f32 {
    let share = share_of(set);
    if share == 1.0 || set.own_weight {
        return weight;
    }
    let off = |w: &f32| (set.target_weight - w * share).abs();
    let from = weights_held(record, &set.exercise)
        .and_then(|held| held.min_by(|a, b| off(a).total_cmp(&off(b))))
        .filter(|w| is_share(set.target_weight, share, *w));
    match from {
        Some(from) if (weight - set.target_weight).abs() < 0.05 => from,
        Some(_) => weight / share,
        None => weight,
    }
}

/// Whether a set finished at `ended_at_ms` was done early: before the rest
/// of the previous done set in the whole workout (any exercise, warmups
/// included) had ended.
fn done_early(record: &WorkoutRecord, ended_at_ms: i64) -> bool {
    record
        .completed_sets
        .iter()
        .filter(|set| set.ended_at_ms > 0 && set.ended_at_ms < ended_at_ms)
        .max_by_key(|set| set.ended_at_ms)
        .is_some_and(|set| ended_at_ms < set.rest_until_ms)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::pb::{CompletedSet, Workout};

    fn proposed(id: &str, ex: &str, weight: f32, reps: i32) -> ProposedSet {
        ProposedSet {
            id: id.to_string(),
            exercise: ex.to_string(),
            target_weight: weight,
            target_reps: reps,
            ..Default::default()
        }
    }

    fn completed(proposed_id: &str, reps: i32, weight: f32, ended_at_ms: i64) -> CompletedSet {
        CompletedSet {
            proposed_set_id: proposed_id.to_string(),
            actual_reps: reps,
            actual_weight: weight,
            ended_at_ms,
            ..Default::default()
        }
    }

    /// One session: one set per entry of `actuals` at `weight`, each
    /// targeting `target` reps.
    fn session(ex: &str, weight: f32, target: i32, actuals: &[i32]) -> WorkoutRecord {
        let mut record = WorkoutRecord::new(
            Workout {
                id: "w1".to_string(),
                started_at_ms: 1000,
                ended_at_ms: 5000,
                ..Default::default()
            },
            Vec::new(),
            Vec::new(),
        );
        for (i, actual) in actuals.iter().enumerate() {
            let set_id = format!("s{i}");
            record
                .proposed_sets
                .push(proposed(&set_id, ex, weight, target));
            record
                .completed_sets
                .push(completed(&set_id, *actual, weight, 2000 + i as i64));
        }
        record
    }

    fn outcome<'r>(record: &'r WorkoutRecord, ex: &str) -> SessionOutcome<'r> {
        session_outcome(record, ex).expect("the lift was done")
    }

    #[test]
    fn sets_come_in_the_order_done_and_are_judged_by_their_target() {
        let record = session("squat", 200.0, 5, &[5, 6, 5]);
        let hit = outcome(&record, "squat");
        assert!(hit.all_hit());
        assert_eq!(hit.sets.len(), 3);
        assert_eq!((hit.sets[1].reps, hit.sets[1].weight), (6, 200.0));
        assert_eq!(
            (hit.workout_id, hit.started_at_ms, hit.at_ms),
            ("w1", 1000, 5000)
        );

        let record = session("squat", 200.0, 5, &[5, 5, 4]);
        let miss = outcome(&record, "squat");
        assert!(!miss.all_hit() && !miss.stopped_early);
        assert!(!miss.sets[2].hit);
    }

    /// Two sets of a workout with one id: what was done was the later one,
    /// whatever it is.
    #[test]
    fn the_later_of_two_sets_with_one_id_is_the_one_done() {
        let mut record = session("squat", 200.0, 5, &[5, 5]);
        record.proposed_sets.push(proposed("s1", "squat", 220.0, 6));
        let told = outcome(&record, "squat");
        assert_eq!(told.sets.len(), 2);
        assert_eq!((told.sets[1].asked, told.sets[1].hit), (220.0, false));

        // Not of this lift, a warmup or cancelled: the lift has only the
        // first, and still nothing left to do.
        let not_told: [fn(&mut ProposedSet); 3] = [
            |s| s.exercise = "row".into(),
            |s| s.warmup = true,
            |s| s.cancelled = true,
        ];
        for change in not_told {
            let mut record = record.clone();
            change(record.proposed_sets.last_mut().unwrap());
            let told = outcome(&record, "squat");
            assert_eq!(told.sets.len(), 1);
            assert!(!told.stopped_early);
        }
    }

    /// A miss done before the previous set's rest ended is rushed, not a
    /// real miss, and every set was done: not stopped early.
    #[test]
    fn a_miss_done_early_is_rushed() {
        let mut record = session("squat", 200.0, 8, &[8, 8, 6]);
        record.completed_sets[1].rest_until_ms = record.completed_sets[1].ended_at_ms + 10;
        let outcome = outcome(&record, "squat");
        assert!(outcome.rushed && !outcome.stopped_early);
        assert!(outcome.excused() && !outcome.all_hit());
        assert_eq!(outcome.sets.len(), 2, "the rushed miss is not judged");
    }

    /// A hit done before the rest ended is just a hit.
    #[test]
    fn a_hit_done_early_is_not_rushed() {
        let mut record = session("squat", 200.0, 8, &[8, 8, 8]);
        record.completed_sets[1].rest_until_ms = record.completed_sets[1].ended_at_ms + 10;
        let outcome = outcome(&record, "squat");
        assert!(!outcome.rushed && outcome.all_hit());
    }

    /// A working set left undone (removed, or the workout ended) is
    /// stopping early.
    #[test]
    fn an_undone_working_set_stops_the_session_early() {
        let mut record = session("squat", 200.0, 6, &[6]);
        let mut cancelled = proposed("x1", "squat", 200.0, 6);
        cancelled.cancelled = true;
        record.proposed_sets.push(cancelled);
        assert!(outcome(&record, "squat").stopped_early);
        assert!(!outcome(&record, "squat").rushed);

        let mut record = session("squat", 200.0, 6, &[6]);
        record.proposed_sets.push(proposed("x2", "squat", 200.0, 6));
        assert!(outcome(&record, "squat").stopped_early);
    }

    /// Rungs are kept apart from the working sets; warmups say nothing.
    #[test]
    fn rungs_are_apart_and_warmups_are_left_out() {
        let mut record = session("squat", 95.0, 5, &[5, 5]);
        for (i, weight) in [45.0, 65.0].iter().enumerate() {
            let id = format!("rung{i}");
            let mut rung = proposed(&id, "squat", *weight, 5);
            rung.calibration = true;
            record.proposed_sets.push(rung);
            record
                .completed_sets
                .push(completed(&id, 5 - i as i32, *weight, 1500 + i as i64));
        }
        let mut warm = proposed("warm", "squat", 45.0, 5);
        warm.warmup = true;
        record.proposed_sets.push(warm);
        record.completed_sets.push(completed("warm", 1, 45.0, 1400));
        let outcome = outcome(&record, "squat");
        assert!(outcome.all_hit());
        assert_eq!(outcome.rungs.len(), 2);
        assert!(outcome.rungs[0].hit && !outcome.rungs[1].hit);
    }
}
