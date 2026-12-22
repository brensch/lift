//! One scenario run through the app's API: the lifter starts, lifts and
//! ends each session, as scripted.

use super::*;

impl<'a> Runner<'a> {
    pub(super) fn new(sc: &'a Scenario) -> Self {
        let mut app = App::new(sc.id);
        app.call(T0 - DAY, |c| {
            c.complete_onboarding(CompleteOnboardingRequest {
                unit: sc.unit as i32,
                library_ids: vec!["stronglifts_a".into(), "stronglifts_b".into()],
            })
        });
        let unit = schlift_core::weight_units::unit_from_proto(sc.unit as i32);
        app.start_at(T0 - DAY, sc.strength, unit);
        // The built-in rules these scenarios judge, not StrongLifts' own
        // 5×5 that taking its two workouts brings.
        app.call(T0 - DAY, |c| {
            c.reset_program(ResetProgramRequest::default())
        });
        let starting = app.account.starting_weights.clone();
        let mut templates = [String::new(), String::new()];
        for (slot, (library_id, lifts)) in [("stronglifts_a", A), ("stronglifts_b", B)]
            .into_iter()
            .enumerate()
        {
            let mut t = schlift_core::api::template_of(
                app.account
                    .program
                    .workouts
                    .iter()
                    .find(|t| {
                        schlift_core::template_library::library()
                            .iter()
                            .any(|e| e.id == library_id && e.name == t.name)
                    })
                    .expect("onboarding copied it"),
            );
            t.exercises = lifts.iter().map(|e| e.to_string()).collect();
            templates[slot] = t.id.clone();
            app.call(T0 - DAY + 60_000, |c| {
                c.save_template(SaveTemplateRequest { template: Some(t) })
            });
        }
        Self {
            sc,
            app,
            templates,
            starting,
            set_labels: HashMap::new(),
            workout_sessions: HashMap::new(),
            last: HashMap::new(),
            held: HashMap::new(),
            flags: Vec::new(),
        }
    }

    pub(super) fn unit(&self) -> AppWeightUnit {
        self.app.unit()
    }

    /// A weight in the user's unit, rounded for the page.
    pub(super) fn w(&self, lb: f32) -> J {
        match self.unit() {
            AppWeightUnit::Lb => num(lb),
            AppWeightUnit::Kg => num(pounds_to_kg(lb)),
        }
    }

    /// A max: a weight, or reps for a bodyweight lift.
    pub(super) fn m(&self, ex: &str, max: f32) -> J {
        if is_bodyweight(ex) {
            num(max)
        } else {
            self.w(max)
        }
    }

    pub(super) fn shown(&self, ex: &str, max: f32) -> String {
        match self.m(ex, max) {
            J::Num(x) if is_bodyweight(ex) => format!("{x} reps"),
            J::Num(x) => format!("{x} {}", self.unit_name()),
            _ => String::new(),
        }
    }

    pub(super) fn unit_name(&self) -> &'static str {
        match self.unit() {
            AppWeightUnit::Lb => "lb",
            AppWeightUnit::Kg => "kg",
        }
    }

    /// The reps the lifter manages on a calibration rung: what its true max
    /// allows at the weight (Epley), at most the rung's five, none at all
    /// when it is past the max.
    fn rung_reps(&self, ex: &str, weight: f32, target: i32) -> i32 {
        self.reps_possible(ex, weight).clamp(0, target)
    }

    /// The lifter's true one-rep max for `ex`, in pounds.
    fn true_max(&self, ex: &str) -> f32 {
        let base = self
            .starting
            .get(ex)
            .copied()
            .unwrap_or_else(|| starting_weight_lb(ex, self.unit()));
        base * (self.sc.strength_factor)(ex)
    }

    /// The most reps the lifter's true max allows at `weight` (Epley).
    fn reps_possible(&self, ex: &str, weight: f32) -> i32 {
        (30.0 * (self.true_max(ex) / weight - 1.0) + 1e-3).floor() as i32
    }

    /// The specific jump the lifter types after a full rung at `weight`
    /// (`Answers::Jumps`), in pounds: none with 0–1 left, or when it
    /// rounds to nothing.
    fn jump_lb(&self, ex: &str, weight: f32, reps: i32) -> Option<f32> {
        if self.reps_possible(ex, weight) - reps <= 1 {
            return None;
        }
        let target = self.true_max(ex) / (1.0 + 6.0 / 30.0);
        let jump = match self.unit() {
            AppWeightUnit::Lb => ((target - weight) / 5.0).floor() * 5.0,
            AppWeightUnit::Kg => kg_to_pounds((pounds_to_kg(target - weight) / 2.5).floor() * 2.5),
        };
        (jump > 0.0).then_some(jump.min(weight * 2.0))
    }

    /// What the lifter answers after a full rung of `reps` at `weight`.
    fn reps_left(&self, ex: &str, weight: f32, reps: i32) -> RepsLeft {
        match self.reps_possible(ex, weight) - reps {
            ..=1 => RepsLeft::ZeroToOne,
            2..=4 => RepsLeft::TwoToFour,
            _ => RepsLeft::FivePlus,
        }
    }

    fn mutate(&mut self, now_ms: i64, m: Mutation) -> GetWorkoutResponse {
        self.app.mutate(now_ms, m)
    }

    fn run(mut self) -> J {
        let mut t = T0;
        let mut sessions_json = Vec::new();
        for (i, session) in self.sc.sessions.clone().iter().enumerate() {
            let n = i + 1;
            if i > 0 {
                let usual = [3, 2, 2][i % 3]; // Mon → Wed → Fri → Mon
                let days = if session.gap_days > 0 {
                    session.gap_days
                } else {
                    usual
                };
                t = (t - (t - T0).rem_euclid(DAY)) + days * DAY;
            }
            for o in &session.overrides {
                let o = o.clone();
                self.app.call(t - HOUR, |c| c.set_override(o));
            }
            sessions_json.push(self.session(n, session, t));
        }
        let previews = self.previews(t + DAY);
        let replayed = Account::fold(&self.app.log);
        assert!(
            replayed == self.app.account,
            "{}: replaying the log rebuilds the account",
            self.sc.id
        );
        let lifts: Vec<J> = {
            let mut all: Vec<&str> = A.to_vec();
            all.extend(B.iter().filter(|e| !A.contains(e)));
            all.into_iter()
                .map(|ex| {
                    let r = builtin().resolve(ex, Default::default());
                    J::Obj(vec![
                        ("exercise", s(name(ex))),
                        ("name", s(exercise_display_name(ex))),
                        ("rest_seconds", J::Int(r.rest_seconds as i64)),
                        ("rep_low", J::Int(r.rep_low as i64)),
                        ("rep_high", J::Int(r.rep_high as i64)),
                        ("bodyweight", J::Bool(is_bodyweight(ex))),
                        (
                            "starting_weight",
                            self.starting.get(ex).map_or(J::Null, |w| self.w(*w)),
                        ),
                    ])
                })
                .collect()
        };
        J::Obj(vec![
            ("id", s(self.sc.id)),
            ("title", s(self.sc.title)),
            ("description", s(self.sc.description)),
            ("unit", s(self.unit_name())),
            ("strength", num(self.sc.strength * 100.0)),
            ("rest_factor", num(self.sc.rest_factor)),
            ("lifts", J::Arr(lifts)),
            ("flags", J::Arr(self.flags.iter().map(Flag::json).collect())),
            ("sessions", J::Arr(sessions_json)),
            ("previews", previews),
        ])
    }

    fn session(&mut self, n: usize, script: &Session, start: i64) -> J {
        let template_id = self.templates[script.template_b as usize].clone();
        let costs = Planner::new(&self.app.account, start).costs().clone();
        let started = self.app.call(start, |c| {
            c.start_workout(StartWorkoutRequest {
                template_id,
                started_at_ms: start,
                ..Default::default()
            })
        });
        let id = started.id.clone();
        self.workout_sessions.insert(id.clone(), n);
        let decisions: Vec<ExerciseDecision> = started
            .exercise_logs
            .iter()
            .filter_map(|l| l.decision.clone())
            .collect();
        let mut t = start + 60_000;
        for ex in &script.skip {
            let ex = *ex;
            self.mutate(
                t,
                Mutation::RemoveExercise(RemoveExerciseRequest {
                    workout_id: id.clone(),
                    exercise: ex.to_string(),
                }),
            );
        }
        let mut lowered: Option<String> = None;
        let mut opened: Vec<String> = Vec::new();
        let mut ended = false;
        loop {
            let state = self.app.workout(t, &id);
            let Some(next) = state.next_up_set.clone() else {
                break;
            };
            let ex = next.exercise.as_str();
            let decision = decisions.iter().find(|d| d.exercise == next.exercise);
            let working = !next.warmup && !next.calibration;
            let done_working = state
                .completed_sets
                .iter()
                .filter(|c| {
                    state.proposed_sets.iter().any(|p| {
                        p.id == c.proposed_set_id
                            && p.exercise == next.exercise
                            && !p.warmup
                            && !p.calibration
                    })
                })
                .count();
            let set_no = done_working + 1;
            let of = decision.map_or(0, |d| d.sets as usize);
            if next.calibration && !opened.iter().any(|o| o == ex) {
                opened.push(ex.to_string());
                if let Some((_, of_five)) = script.open_at.iter().find(|(e, _)| *e == ex) {
                    let five = self.true_max(ex) / (1.0 + 5.0 / 30.0);
                    let to = snap_weight_lb(ex, five * of_five, self.unit());
                    let workout_id = id.clone();
                    self.mutate(
                        t,
                        Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
                            workout_id,
                            exercise: ex.to_string(),
                            working_weight: to,
                            target_reps: 0,
                            ..Default::default()
                        }),
                    );
                    continue;
                }
            }
            if working {
                if let Some((lex, from, fraction)) = script.lower {
                    if lex == ex && set_no == from && lowered.as_deref() != Some(ex) {
                        let to =
                            snap_weight_lb(ex, next.target_weight * (1.0 - fraction), self.unit());
                        let workout_id = id.clone();
                        self.mutate(
                            t,
                            Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
                                workout_id,
                                exercise: ex.to_string(),
                                working_weight: to,
                                target_reps: 0,
                                ..Default::default()
                            }),
                        );
                        lowered = Some(ex.to_string());
                        continue;
                    }
                }
            }
            let reps = if next.calibration {
                self.rung_reps(ex, next.target_weight, next.target_reps)
            } else if working {
                let short = script
                    .short
                    .iter()
                    .filter(|(sex, _)| *sex == ex && set_no == of)
                    .map(|(_, k)| *k)
                    .sum::<i32>();
                (next.target_reps - short).max(0)
            } else {
                next.target_reps
            };
            self.mutate(
                t,
                Mutation::StartSet(StartSetRequest {
                    workout_id: id.clone(),
                    proposed_set_id: next.id.clone(),
                    started_at_ms: t,
                }),
            );
            t += LIFT_MS;
            let done = self.mutate(
                t,
                Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: id.clone(),
                    proposed_set_id: next.id.clone(),
                    actual_reps: reps,
                    actual_weight: next.target_weight,
                    completed_at_ms: t,
                }),
            );
            let rest_until_ms = rest_after(&done, &next.id).unwrap_or(t);
            if next.calibration {
                let asked = self.app.workout(t, &id).rung_question_set_id;
                if asked == next.id {
                    let jump = (self.sc.answers == Answers::Jumps)
                        .then(|| self.jump_lb(ex, next.target_weight, reps))
                        .flatten();
                    let reps_left = match (self.sc.answers, jump) {
                        (_, Some(_)) => RepsLeft::Unspecified,
                        // A lifter who doesn't engage still has to answer now;
                        // a conservative "a couple left" climbs the usual rung.
                        (Answers::Never, None) => RepsLeft::TwoToFour,
                        (_, None) => self.reps_left(ex, next.target_weight, reps),
                    };
                    self.mutate(
                        t + 5_000,
                        Mutation::AnswerRung(AnswerRungRequest {
                            workout_id: id.clone(),
                            proposed_set_id: next.id.clone(),
                            reps_left: reps_left as i32,
                            jump_lb: jump.unwrap_or(0.0),
                        }),
                    );
                }
            }
            let asked = rest_until_ms - t;
            let rest = if working {
                (asked as f32 * self.sc.rest_factor).round() as i64
            } else {
                asked
            };
            if working {
                if script
                    .end_after
                    .is_some_and(|(e, k)| e == ex && (k == set_no || (k == 99 && set_no == of)))
                {
                    t += 60_000;
                    let workout_id = id.clone();
                    self.app.call(t, |c| {
                        c.end_workout(EndWorkoutRequest {
                            workout_id,
                            ended_at_ms: t,
                            rating: None,
                        })
                    });
                    ended = true;
                    break;
                }
                if script.remove_after == Some((ex, set_no)) {
                    let workout_id = id.clone();
                    self.mutate(
                        t + 10_000,
                        Mutation::RemoveExercise(RemoveExerciseRequest {
                            workout_id,
                            exercise: ex.to_string(),
                        }),
                    );
                }
            }
            t += rest.max(0);
        }
        if !ended {
            let workout_id = id.clone();
            self.app.call(t, |c| {
                c.end_workout(EndWorkoutRequest {
                    workout_id,
                    ended_at_ms: t,
                    rating: None,
                })
            });
        }
        let state = self.app.workout(t, &id);
        let progress = self.app.view(t).get_exercise_progress();
        let ran = Ran {
            n,
            script,
            start,
            end: t,
            state: &state,
            progress: &progress,
        };
        self.record_session(&ran, &decisions, &costs)
    }
}

pub(super) fn runner_run(runner: Runner, warnings: &mut Vec<String>) -> J {
    let id = runner.sc.id;
    let json = runner.run();
    if let J::Obj(fields) = &json {
        if let Some((_, J::Arr(flags))) = fields.iter().find(|(k, _)| *k == "flags") {
            for f in flags {
                let mut line = String::new();
                f.write(&mut line, 0);
                if line.contains("\"violation\"") {
                    warnings.push(format!("{id}: {line}"));
                }
            }
        }
    }
    json
}
