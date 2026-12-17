//! What a session told the lifter, as the snapshot holds it, and the flags
//! the audit raises on it.

use super::*;

impl<'a> Runner<'a> {
    pub(super) fn record_session(
        &mut self,
        ran: &Ran,
        decisions: &[ExerciseDecision],
        costs: &schlift_core::plan::Costs,
    ) -> J {
        let Ran {
            n,
            script,
            start,
            end,
            ..
        } = *ran;
        let estimated: i32 = decisions.iter().map(|d| d.estimated_seconds).sum();
        let mut lifts = Vec::new();
        for d in decisions {
            let ex = d.exercise.as_str();
            lifts.push(self.record_lift(ran, ex, d));
        }
        // The estimate against the clock, on a session run as planned.
        let actual = (end - start) as f32 / 60_000.0;
        let planned = estimated as f32 / 60.0;
        let as_planned = script.skip.is_empty()
            && script.end_after.is_none()
            && script.remove_after.is_none()
            && decisions.iter().all(|d| !d.calibration);
        if as_planned && (actual - planned).abs() >= 5.0 && (actual - planned).abs() >= 0.1 * actual
        {
            self.flags.push(Flag {
                severity: Severity::Info,
                kind: "estimate_off",
                session: n,
                exercise: None,
                detail: format!(
                    "estimated {planned:.1} min, took {actual:.1} min with the lifter resting \
                     as recorded"
                ),
            });
        }
        J::Obj(vec![
            ("n", J::Int(n as i64)),
            ("date", s(date(start))),
            ("day", J::Int((start - T0).div_euclid(DAY))),
            ("template", s(if script.template_b { "B" } else { "A" })),
            ("note", s(script.note.clone())),
            ("estimated_minutes", num(estimated as f32 / 60.0)),
            ("actual_minutes", num(actual)),
            (
                "sets",
                J::Arr(decisions.iter().map(|d| J::Int(d.sets as i64)).collect()),
            ),
            (
                "costs",
                J::Obj(vec![
                    ("set_seconds", num(costs.set_seconds)),
                    ("rest_factor", num(costs.rest_factor)),
                    ("warmup_seconds", num(costs.warmup_seconds)),
                    ("between_seconds", num(costs.between_seconds)),
                ]),
            ),
            ("lifts", J::Arr(lifts)),
        ])
    }

    fn reason_json(&self, ex: &str, r: &PlanReason) -> J {
        let kind = reason_kind(r.kind);
        let versus = matches!(
            kind,
            PlanReasonKind::WeightUp
                | PlanReasonKind::WeightDown
                | PlanReasonKind::RepsUp
                | PlanReasonKind::RepsDown
                | PlanReasonKind::SameAsLast
        );
        // Against last time: weights, or for a bodyweight lift its reps.
        let (before, after) = if versus && is_bodyweight(ex) {
            (r.reps_before as f32, r.reps_after as f32)
        } else {
            (r.before, r.after)
        };
        let value = |x: f32| match kind {
            _ if versus && !is_bodyweight(ex) => self.w(x),
            _ => self.m(ex, x),
        };
        let mut detail = Vec::new();
        if versus {
            let cause = PlanChangeCause::try_from(r.cause).unwrap_or(PlanChangeCause::Unspecified);
            detail.push(format!(
                "{}; {}×{} last time, {}×{} now",
                cause
                    .as_str_name()
                    .strip_prefix("PLAN_CHANGE_CAUSE_")
                    .unwrap_or_default(),
                r.sets_before,
                r.reps_before,
                r.sets_after,
                r.reps_after
            ));
            if r.days_off > 0 {
                detail.push(format!("{} days off", r.days_off));
            }
        }
        match kind {
            PlanReasonKind::TimeOff => detail.push(format!("{} days off", r.days_off)),
            PlanReasonKind::FirstTime if is_bodyweight(ex) => {
                detail.push("bottom of the range".into())
            }
            PlanReasonKind::FirstTime => detail.push(format!(
                "ramp from {} (starting weight {})",
                self.shown(ex, r.after),
                if r.before > 0.0 {
                    self.shown(ex, r.before)
                } else {
                    "none".into()
                }
            )),
            PlanReasonKind::UserSet => detail.push(format!("set {}", date(r.at_ms))),
            _ => {}
        }
        if let Some(n) = self.workout_sessions.get(&r.workout_id) {
            detail.push(format!("from session {n}"));
        }
        if let Some(label) = self.set_labels.get(&r.set_id) {
            detail.push(format!("shown by {label}"));
        }
        J::Obj(vec![
            ("kind", s(reason_name(r.kind))),
            ("before", value(before)),
            ("after", value(after)),
            ("detail", s(detail.join("; "))),
        ])
    }

    fn record_lift(&mut self, ran: &Ran, ex: &str, d: &ExerciseDecision) -> J {
        let Ran {
            n,
            script,
            start,
            state,
            progress,
            ..
        } = *ran;
        let bodyweight = is_bodyweight(ex);
        let kinds: Vec<PlanReasonKind> = d.reasons.iter().map(|r| reason_kind(r.kind)).collect();
        let overridden = kinds.contains(&PlanReasonKind::UserSet)
            && self.app.account.overrides.contains_key(&d.exercise);
        let fixed_sets = self
            .app
            .account
            .overrides
            .get(&d.exercise)
            .and_then(|o| o.sets)
            .is_some();

        // What was done, in order.
        let by_id: HashMap<&str, &ProposedSet> = state
            .proposed_sets
            .iter()
            .map(|p| (p.id.as_str(), p))
            .collect();
        let mut done: Vec<(&CompletedSet, &ProposedSet)> = state
            .completed_sets
            .iter()
            .filter_map(|c| by_id.get(c.proposed_set_id.as_str()).map(|p| (c, *p)))
            .filter(|(_, p)| p.exercise == d.exercise)
            .collect();
        done.sort_by_key(|(c, _)| c.ended_at_ms);
        let (mut warm, mut rung, mut work) = (0, 0, 0);
        let mut sets_json = Vec::new();
        let mut missed = false;
        let mut working_weights = Vec::new();
        for (c, p) in &done {
            let (kind, k) = if p.warmup {
                warm += 1;
                ("warmup", warm)
            } else if p.calibration {
                rung += 1;
                ("rung", rung)
            } else {
                work += 1;
                working_weights.push(c.actual_weight);
                ("work", work)
            };
            let hit = c.actual_reps >= p.target_reps;
            if kind == "work" {
                missed |= !hit;
                // Working sets after a ramp: their reps are the plan's too.
                if d.calibration
                    && !bodyweight
                    && !(d.rep_low..=d.rep_high).contains(&p.target_reps)
                    && !overridden
                {
                    self.flags.push(Flag {
                        severity: Severity::Violation,
                        kind: "reps_out_of_range",
                        session: n,
                        exercise: Some(ex.to_string()),
                        detail: format!(
                            "after the ramp: {} reps, outside {}–{}",
                            p.target_reps, d.rep_low, d.rep_high
                        ),
                    });
                }
            }
            if kind != "warmup" {
                let label = if kind == "rung" {
                    format!("session {n} rung {k}")
                } else {
                    format!("session {n} set {k}")
                };
                self.set_labels.insert(p.id.clone(), label);
            }
            if kind == "warmup" {
                continue;
            }
            let mut fields = vec![
                ("kind", s(kind)),
                ("n", J::Int(k)),
                ("target_reps", J::Int(p.target_reps as i64)),
                ("target_weight", self.w(p.target_weight)),
                ("reps", J::Int(c.actual_reps as i64)),
                ("weight", self.w(c.actual_weight)),
                ("hit", J::Bool(hit)),
            ];
            if kind == "rung" && c.actual_reps < too_heavy_reps() {
                fields.push(("too_heavy", J::Bool(true)));
            }
            if kind == "rung" && c.reps_left != RepsLeft::Unspecified as i32 {
                fields.push(("reps_left", s(reps_left_name(c.reps_left))));
            }
            if kind == "rung" && c.jump_lb > 0.0 {
                let jump = match self.w(c.jump_lb) {
                    J::Num(x) => format!("+{x} {}", self.unit_name()),
                    _ => String::new(),
                };
                fields.push(("jump", J::Str(jump)));
            }
            sets_json.push(J::Obj(fields));
        }
        let removed = script.skip.contains(&ex);
        let undone = (d.sets as i64 - work).max(0);

        let changes: Vec<&WeightChange> = state
            .exercise_logs
            .iter()
            .find(|l| {
                l.decision
                    .as_ref()
                    .is_some_and(|x| x.exercise == d.exercise)
            })
            .map(|l| l.changes.iter().collect())
            .unwrap_or_default();
        let user_lowered = changes
            .iter()
            .any(|c| c.cause == WeightChangeCause::UserAdjust as i32 && c.after < c.before);
        let changes_json: Vec<J> = changes
            .iter()
            .map(|c| {
                J::Obj(vec![
                    ("cause", s(cause_name(c.cause))),
                    ("before", self.w(c.before)),
                    ("after", self.w(c.after)),
                    ("minute", J::Int((c.at_ms - start).div_euclid(60_000))),
                ])
            })
            .collect();

        let point = progress
            .exercises
            .iter()
            .find(|p| p.exercise == d.exercise)
            .and_then(|p| {
                p.points.iter().find(|pt| {
                    pt.workout_id == state.workout.as_ref().map_or("", |w| w.id.as_str())
                })
            })
            .cloned();
        let max_after = point.as_ref().map(|p| p.estimated_max).filter(|m| *m > 0.0);
        let workout_id = state
            .workout
            .as_ref()
            .map_or(String::new(), |w| w.id.clone());
        let end = state.workout.as_ref().map_or(start, |w| w.ended_at_ms);
        let outcome = self
            .app
            .view(end)
            .exercise_plan(ex)
            .decision
            .and_then(|next| next.reasons.first().cloned())
            .filter(|r| r.workout_id == workout_id);

        // ── The audit ──
        let mut found: Vec<(Severity, &'static str, String)> = Vec::new();
        // Reps past the top are the rule only while the next weight step
        // is out of reach at the bottom of the range (a big dumbbell jump).
        let step_out_of_reach = d.reps > d.rep_high && {
            let up = snap_weight_lb(
                ex,
                d.weight + progression_increment_lb(ex, self.unit()),
                self.unit(),
            );
            reps_covered(d.max, up, d.sets, false) < d.rep_low
        };
        if !d.calibration
            && !(d.rep_low..=d.rep_high).contains(&d.reps)
            && !overridden
            && !step_out_of_reach
        {
            found.push((
                Severity::Violation,
                "reps_out_of_range",
                format!(
                    "{} reps planned, outside {}–{}",
                    d.reps, d.rep_low, d.rep_high
                ),
            ));
        }
        if !(min_sets()..=max_sets()).contains(&d.sets) && !fixed_sets {
            found.push((
                Severity::Violation,
                "sets_out_of_range",
                format!(
                    "{} sets planned, outside {}–{}",
                    d.sets,
                    min_sets(),
                    max_sets()
                ),
            ));
        }
        let prev = self.last.get(&d.exercise).cloned().unwrap_or_default();
        if let Some(before) = prev.weight.filter(|_| !bodyweight && !d.calibration) {
            let excused = kinds.iter().any(|k| {
                matches!(
                    k,
                    PlanReasonKind::MaxFromMiss | PlanReasonKind::TimeOff | PlanReasonKind::UserSet
                )
            }) || prev.lowered;
            if d.weight + 1e-3 < before && !excused {
                let why = d
                    .reasons
                    .first()
                    .map(|r| reason_name(r.kind))
                    .unwrap_or_default();
                // More sets than last time: the max covers fewer reps across
                // them (half a rep of fatigue a set), and short of the bottom
                // of the range the plan steps down. The rules as written,
                // but a lifter sees the bar get lighter after a good day.
                let more_sets = d.sets > prev.sets;
                found.push((
                    if more_sets {
                        Severity::Warning
                    } else {
                        Severity::Violation
                    },
                    "weight_down",
                    format!(
                        "planned {} × {} after lifting {} × {} last time, with no miss, time \
                         off, override or lowered weight behind it (reason: {why}){}",
                        d.sets,
                        self.shown(ex, d.weight),
                        prev.sets,
                        self.shown(ex, before),
                        if more_sets {
                            "; more sets than last time, so the max covers fewer reps \
                             at the old weight"
                        } else {
                            ""
                        }
                    ),
                ));
            }
        }
        if let (Some(after), true) = (max_after, d.max > 0.0) {
            let stopped = outcome
                .as_ref()
                .is_some_and(|r| reason_kind(r.kind) == PlanReasonKind::Held)
                && (undone > 0 || removed);
            if missed && !stopped && after > d.max + 0.05 {
                found.push((
                    Severity::Violation,
                    "max_up_after_miss",
                    format!(
                        "a set was missed, yet the max went {} → {}",
                        self.shown(ex, d.max),
                        self.shown(ex, after)
                    ),
                ));
            }
            if !missed && work > 0 && undone == 0 && !removed && after + 0.05 < d.max {
                found.push((
                    Severity::Violation,
                    "max_down_after_hit",
                    format!(
                        "every rep hit, yet the max went {} → {}",
                        self.shown(ex, d.max),
                        self.shown(ex, after)
                    ),
                ));
            }
        }
        self.flags
            .extend(found.into_iter().map(|(severity, kind, detail)| Flag {
                severity,
                kind,
                session: n,
                exercise: Some(ex.to_string()),
                detail,
            }));
        // Held with every rep done and nothing lowered: the max did not move
        // although the lifter did all they were asked. Three in a row is a
        // stall (a light lift capped at the top of its range whose next
        // weight step is not covered, or a lift climbing back one step a
        // session from a lowered weight).
        let held_clean = outcome
            .as_ref()
            .is_some_and(|r| reason_kind(r.kind) == PlanReasonKind::Held)
            && !missed
            && work > 0
            && undone == 0
            && !removed
            && !user_lowered;
        let streak = self.held.entry(d.exercise.clone()).or_default();
        *streak = if held_clean { *streak + 1 } else { 0 };
        if *streak == STALL_SESSIONS {
            self.flags.push(Flag {
                severity: Severity::Warning,
                kind: "stalled",
                session: n,
                exercise: Some(ex.to_string()),
                detail: format!(
                    "{STALL_SESSIONS} sessions in a row of every rep hit, yet the max held at \
                     {} (this time {} × {} for {} sets): what the sets show never passes \
                     the max, so the plan cannot move it",
                    self.shown(ex, d.max),
                    self.shown(ex, d.weight),
                    d.reps,
                    d.sets
                ),
            });
        }
        if let Some(last) = working_weights.last() {
            self.last.insert(
                d.exercise.clone(),
                LastDone {
                    weight: Some(*last),
                    lowered: user_lowered,
                    sets: work as i32,
                },
            );
        }

        J::Obj(vec![
            ("exercise", s(name(ex))),
            (
                "decision",
                J::Obj(vec![
                    ("sets", J::Int(d.sets as i64)),
                    ("reps", J::Int(d.reps as i64)),
                    ("weight", self.w(d.weight)),
                    ("rest_seconds", J::Int(d.rest_seconds as i64)),
                    ("warmups", J::Bool(d.warmups)),
                    ("calibration", J::Bool(d.calibration)),
                    ("max", self.m(ex, d.max)),
                    ("estimated_seconds", J::Int(d.estimated_seconds as i64)),
                    (
                        "reasons",
                        J::Arr(d.reasons.iter().map(|r| self.reason_json(ex, r)).collect()),
                    ),
                ]),
            ),
            ("removed", J::Bool(removed)),
            ("undone", J::Int(undone)),
            ("warmups_done", J::Int(warm)),
            ("done", J::Arr(sets_json)),
            ("changes", J::Arr(changes_json)),
            (
                "outcome",
                outcome
                    .as_ref()
                    .map_or(J::Null, |r| self.reason_json(ex, r)),
            ),
            ("max_after", max_after.map_or(J::Null, |m| self.m(ex, m))),
            (
                "top_weight",
                point.as_ref().map_or(J::Null, |p| self.w(p.top_weight)),
            ),
        ])
    }

    /// Home's preview of every template.
    pub(super) fn previews(&mut self, now_ms: i64) -> J {
        if !self.sc.previews {
            return J::Arr(Vec::new());
        }
        let ids: Vec<String> = self
            .sc
            .preview_library
            .iter()
            .map(|s| s.to_string())
            .collect();
        if !ids.is_empty() {
            self.app.call(now_ms - 600_000, |c| {
                c.add_library_templates(AddLibraryTemplatesRequest {
                    library_ids: ids,
                    ..Default::default()
                })
            });
        }
        let mut rows = Vec::new();
        let home = self.app.view(now_ms).home();
        for t in &home.templates {
            let Some(plan) = home.template_plans.iter().find(|p| p.template_id == t.id) else {
                continue;
            };
            let decisions: Vec<&ExerciseDecision> = plan
                .plans
                .iter()
                .filter_map(|p| p.decision.as_ref())
                .collect();
            rows.push(J::Obj(vec![
                ("template", s(t.name.clone())),
                (
                    "estimated_minutes",
                    num(plan.estimated_seconds as f32 / 60.0),
                ),
                (
                    "lifts",
                    J::Arr(
                        decisions
                            .iter()
                            .map(|d| {
                                let ex = d.exercise.as_str();
                                J::Obj(vec![
                                    ("exercise", s(name(ex))),
                                    ("sets", J::Int(d.sets as i64)),
                                    ("reps", J::Int(d.reps as i64)),
                                    ("weight", self.w(d.weight)),
                                    ("estimated_seconds", J::Int(d.estimated_seconds as i64)),
                                ])
                            })
                            .collect(),
                    ),
                ),
            ]));
        }
        J::Arr(rows)
    }
}
