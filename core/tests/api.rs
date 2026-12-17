//! The account's API end to end, as the app uses it: onboarding → home →
//! start → sets done → end → the next plan follows. Every test also checks
//! that replaying the recorded events rebuilds exactly the same account.

use schlift_core::account::{Account, CoreError};
use schlift_core::api::{Call, View};
use schlift_core::events::{Event, Fact, WorkoutStarted};
use schlift_core::pb::workout_mutation::Mutation;
use schlift_core::pb::*;
use uuid::Uuid;

/// One change to a workout, as the app sends it.
fn mutation(m: Mutation) -> WorkoutMutation {
    WorkoutMutation { mutation: Some(m) }
}

/// A plausible "now" for tests that read the clock.
const NOW: i64 = 1_800_000_000_000;
const DAY: i64 = 24 * 3_600_000;

/// The phone, minus storage: an account, a clock and the event log.
struct App {
    account: Account,
    now_ms: i64,
    log: Vec<Event>,
}

impl App {
    fn new() -> Self {
        Self {
            account: Account::default(),
            now_ms: NOW,
            log: Vec::new(),
        }
    }

    fn view(&self) -> View<'_> {
        View::new(&self.account, self.now_ms)
    }

    fn call(&mut self) -> Recording<'_> {
        let id = Uuid::new_v4().to_string();
        Recording {
            call: Call::new(&mut self.account, self.now_ms, id),
            log: &mut self.log,
        }
    }
}

/// A call whose events land in the app's log when it's done.
struct Recording<'a> {
    call: Call<'a>,
    log: &'a mut Vec<Event>,
}

impl<'a> std::ops::Deref for Recording<'a> {
    type Target = Call<'a>;
    fn deref(&self) -> &Self::Target {
        &self.call
    }
}

impl std::ops::DerefMut for Recording<'_> {
    fn deref_mut(&mut self) -> &mut Self::Target {
        &mut self.call
    }
}

impl Drop for Recording<'_> {
    fn drop(&mut self) {
        self.log.append(&mut self.call.events);
    }
}

impl Drop for App {
    /// Replaying the log rebuilds the account exactly: the same ids, the
    /// same times, the same everything.
    fn drop(&mut self) {
        if std::thread::panicking() {
            return;
        }
        assert_eq!(Account::fold(&self.log), self.account, "replay rebuilds it");
        // The server's fold is the same, less every heart-rate reading.
        let mut server = self.account.clone();
        server.without_heart_rate = true;
        for record in &mut server.workouts {
            std::sync::Arc::make_mut(record).heart_rate.clear();
        }
        assert_eq!(
            Account::fold_without_heart_rate(&self.log),
            server,
            "the server's fold is the phone's without heart rate"
        );
    }
}

/// Setup's defaults (the StrongLifts workouts), then the built-in rules
/// again: what most of these tests walk is the estimated max.
fn onboard(app: &mut App, unit: WeightUnit) -> GetHomeResponse {
    app.call()
        .complete_onboarding(CompleteOnboardingRequest {
            unit: unit as i32,
            ..Default::default()
        })
        .unwrap();
    app.call()
        .reset_program(ResetProgramRequest::default())
        .unwrap();
    app.view().home()
}

fn home(app: &mut App) -> GetHomeResponse {
    app.view().get_home(GetHomeRequest::default()).unwrap()
}

/// The lift's plan on its own at the app's now.
fn plan(app: &App, exercise: &str) -> ExerciseDecision {
    app.view()
        .exercise_plan(exercise)
        .decision
        .expect("every plan has a decision")
}

fn kinds(d: &ExerciseDecision) -> Vec<PlanReasonKind> {
    d.reasons
        .iter()
        .map(|r| PlanReasonKind::try_from(r.kind).unwrap())
        .collect()
}

/// A finished session of one lift brought in by import: one working set per
/// entry of `reps`, each at `weight` against `target`, ending at `end`.
/// Returns its workout id.
fn import_session(
    app: &mut App,
    exercise: &str,
    weight: f32,
    target: i32,
    reps: &[i32],
    end: i64,
) -> String {
    let id = Uuid::new_v4().to_string();
    let mut workout = ImportedWorkout {
        workout: Some(Workout {
            id: id.clone(),
            name: "Imported".into(),
            started_at_ms: end - 3_600_000,
            ended_at_ms: end,
            ..Default::default()
        }),
        ..Default::default()
    };
    for (n, done) in reps.iter().enumerate() {
        let set_id = format!("{id}:{n}");
        workout.proposed_sets.push(ProposedSet {
            id: set_id.clone(),
            workout_id: id.clone(),
            workout_order: n as i32,
            exercise: exercise.to_string(),
            target_reps: target,
            target_weight: weight,
            rest_seconds: 120,
            ..Default::default()
        });
        workout.completed_sets.push(CompletedSet {
            id: format!("{set_id}:done"),
            workout_id: id.clone(),
            proposed_set_id: set_id,
            actual_reps: *done,
            actual_weight: weight,
            ended_at_ms: end - 600_000 + n as i64 * 100_000,
            ..Default::default()
        });
    }
    app.call()
        .import_history(ImportHistory {
            workouts: vec![workout],
            starting_weights: vec![],
        })
        .unwrap();
    id
}

fn start(app: &mut App, exercises: &[&str]) -> StartWorkoutResponse {
    app.call()
        .start_workout(StartWorkoutRequest {
            exercises: exercises.iter().map(|e| e.to_string()).collect(),
            ..Default::default()
        })
        .unwrap()
}

fn working(sets: &[ProposedSet], exercise: &str) -> Vec<ProposedSet> {
    sets.iter()
        .filter(|s| s.exercise == exercise && !s.warmup && !s.calibration && !s.cancelled)
        .cloned()
        .collect()
}

/// Do every working set of a workout at the given reps, a minute apart from
/// `from`, then end it. Returns the end time.
fn finish(
    app: &mut App,
    started: &StartWorkoutResponse,
    reps_for: impl Fn(&ProposedSet) -> i32,
    from: i64,
) -> i64 {
    let mut ts = from;
    for set in started
        .proposed_sets
        .iter()
        .filter(|s| !s.warmup && !s.calibration)
    {
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: set.id.clone(),
                    actual_reps: reps_for(set),
                    actual_weight: set.target_weight,
                    completed_at_ms: ts,
                }))],
            })
            .unwrap();
        ts += 60_000;
    }
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: ts,
            rating: None,
        })
        .unwrap();
    ts
}

fn decision(started: &StartWorkoutResponse, exercise: &str) -> ExerciseDecision {
    started
        .exercise_logs
        .iter()
        .filter_map(|l| l.decision.clone())
        .find(|d| d.exercise == exercise)
        .expect("the lift was planned")
}

const STRONGLIFTS_A: [&str; 3] = ["squat", "barbell_row", "bench_press"];

mod home_and_onboarding {
    use super::*;

    /// Setup is over once finished, or once anything is trained or
    /// imported, however long ago; workouts an assistant saved don't end it.
    #[test]
    fn setup_is_done_by_finishing_it_or_by_training() {
        let mut app = App::new();
        assert!(!home(&mut app).setup_done);
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["stronglifts_a".into()],
                ..Default::default()
            })
            .unwrap();
        let saved = home(&mut app);
        assert!(saved.onboarded && !saved.setup_done);
        assert!(onboard(&mut app, WeightUnit::Lb).setup_done);

        let mut imported = App::new();
        let long_ago = NOW - 400 * DAY;
        import_session(&mut imported, "squat", 200.0, 5, &[5, 5, 5], long_ago);
        assert!(home(&mut imported).setup_done);
    }

    /// A brand-new user gets a complete home: a plan for every exercise,
    /// ten volume rows, ten recovery rows, and
    /// onboarded = false so the app can route to setup.
    #[test]
    fn a_fresh_user_gets_a_full_home() {
        let mut app = App::new();
        let response = home(&mut app);

        assert!(!response.onboarded);
        assert!(response.templates.is_empty());
        // A row for every tracked muscle; recovery for every one.
        assert_eq!(response.volume.len(), 13);
        assert_eq!(response.recovery.len(), 14);
        assert_eq!(
            response.plans.len(),
            schlift_core::program::Program::builtin().exercises.len()
        );

        let squat = plan(&app, "squat");
        assert!(squat.calibration, "never done: a ramp");
        assert_eq!(squat.weight, 45.0, "from the empty bar");
        assert_eq!((squat.rep_low, squat.rep_high), (5, 8));
        assert!(squat.warmups);
        assert_eq!(kinds(&squat), vec![PlanReasonKind::FirstTime]);

        let raise = response
            .plans
            .iter()
            .find(|p| p.decision.as_ref().unwrap().exercise == "lateral_raise")
            .unwrap();
        assert_eq!(raise.decision.as_ref().unwrap().weight, 20.0);
        assert_eq!(
            raise.equipment,
            EquipmentKind::Dumbbell as i32,
            "the picker's filter runs off this"
        );
        assert_eq!(raise.last_performed_at_ms, 0);
    }

    /// A lift's first StrongLifts session: the ramp answered Hard settles
    /// the working weight, every rep of the 5×5 there is hit, and the next
    /// session is that weight a step heavier, never back under it.
    #[test]
    fn stronglifts_after_the_ramp_steps_up_from_the_working_sets() {
        let mut app = App::new();
        app.call()
            .complete_onboarding(CompleteOnboardingRequest {
                unit: WeightUnit::Lb as i32,
                strength: Some(0.5),
                ..Default::default()
            })
            .unwrap();
        let started = start(&mut app, &["squat", "overhead_press", "deadlift"]);
        let wid = started.id.clone();
        // As the phone does it: the next set not done, done in full; a rung
        // that asks is answered Hard.
        let mut at = NOW;
        let mut heaviest = 0.0f32;
        let mut proposed = started.proposed_sets.clone();
        let mut done: Vec<String> = Vec::new();
        for _ in 0..60 {
            let Some(set) = proposed
                .iter()
                .find(|p| !p.warmup && !p.cancelled && !done.contains(&p.id))
                .cloned()
            else {
                break;
            };
            done.push(set.id.clone());
            at += 120_000;
            let state = app
                .call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                        workout_id: wid.clone(),
                        proposed_set_id: set.id.clone(),
                        actual_reps: set.target_reps,
                        actual_weight: set.target_weight,
                        completed_at_ms: at,
                    }))],
                })
                .unwrap()
                .workout_state
                .unwrap();
            if set.exercise == "squat" && !set.calibration {
                heaviest = heaviest.max(set.target_weight);
            }
            proposed = state.proposed_sets.clone();
            if state.rung_question_set_id == set.id {
                proposed = app
                    .call()
                    .append_workout_mutations(AppendWorkoutMutationsRequest {
                        mutations: vec![mutation(Mutation::AnswerRung(AnswerRungRequest {
                            workout_id: wid.clone(),
                            proposed_set_id: set.id.clone(),
                            reps_left: RepsLeft::ZeroToOne as i32,
                            jump_lb: 0.0,
                        }))],
                    })
                    .unwrap()
                    .workout_state
                    .unwrap()
                    .proposed_sets;
            }
        }
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(Mutation::EndWorkout(EndWorkoutRequest {
                    workout_id: wid.clone(),
                    ended_at_ms: at + 60_000,
                    rating: None,
                }))],
            })
            .unwrap();
        assert!(heaviest > 0.0, "working sets were done");
        let next = plan(&app, "squat");
        assert!(!next.calibration);
        assert_eq!(next.weight, heaviest + 5.0, "{next:?}");
    }

    /// Setup's default is StrongLifts, and StrongLifts as written: 5×5,
    /// deadlift 1×5, a step heavier each session. Other picks keep the
    /// program's rules.
    #[test]
    fn onboarding_stronglifts_is_five_by_five() {
        let mut app = App::new();
        app.call()
            .complete_onboarding(CompleteOnboardingRequest {
                unit: WeightUnit::Lb as i32,
                ..Default::default()
            })
            .unwrap();
        for (lift, sets) in [("squat", 5), ("barbell_row", 5), ("deadlift", 1)] {
            let d = plan(&app, lift);
            assert_eq!(
                (d.sets, d.reps, d.progression_kind.as_str()),
                (sets, 5, "linear"),
                "{lift}"
            );
        }
        let mut other = App::new();
        other
            .call()
            .complete_onboarding(CompleteOnboardingRequest {
                unit: WeightUnit::Lb as i32,
                library_ids: vec!["stronglifts_a".into(), "butt_stuff".into()],
                ..Default::default()
            })
            .unwrap();
        assert_eq!(plan(&other, "squat").progression_kind, "estimated_max");
    }

    #[test]
    fn onboarding_copies_the_chosen_library_entries() {
        let mut app = App::new();
        app.call()
            .complete_onboarding(CompleteOnboardingRequest {
                unit: WeightUnit::Lb as i32,
                library_ids: vec!["stronglifts_a".into(), "butt_stuff".into()],
                ..Default::default()
            })
            .unwrap();
        let home = app.view().home();
        assert!(home.onboarded);
        let names: Vec<&str> = home.templates.iter().map(|t| t.name.as_str()).collect();
        assert_eq!(names, vec!["StrongLifts A", "Butt Stuff"]);
        assert_eq!(home.template_plans.len(), 2, "each template previewed");

        // An unknown id is refused outright.
        let mut app2 = App::new();
        let err = app2
            .call()
            .complete_onboarding(CompleteOnboardingRequest {
                unit: WeightUnit::Lb as i32,
                library_ids: vec!["nope".into()],
                ..Default::default()
            })
            .unwrap_err();
        assert!(matches!(err, CoreError::InvalidArgument(_)), "{err:?}");
    }

    #[test]
    fn library_lists_and_adds_without_duplicating() {
        let mut app = App::new();
        let library = schlift_core::template_library::load().unwrap();

        // Public listing mirrors the file, in order.
        let listed = app.view().list_template_library().templates;
        assert_eq!(listed.len(), library.len());
        assert_eq!(listed[0].id, library[0].id);
        assert!(listed.iter().any(|t| t.name == "Butt Stuff"));

        let home = onboard(&mut app, WeightUnit::Lb);
        let before = home.templates.len();

        // Adding one new and one already present adds exactly one.
        let already = library
            .iter()
            .find(|e| e.name == home.templates[0].name)
            .unwrap()
            .id
            .clone();
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["butt_stuff".into(), already.clone()],
                ..Default::default()
            })
            .unwrap();
        let home = app.view().home();
        assert_eq!(home.templates.len(), before + 1);
        let added = home.templates.last().unwrap();
        assert_eq!(added.name, "Butt Stuff");

        // A copy is the user's own: saved unchanged it records nothing.
        // A workout is the entry of its name, so the entry is not added
        // again beside it; renamed, it is the user's own, and the entry
        // can be added again.
        let events = app.log.len();
        app.call()
            .save_template(SaveTemplateRequest {
                template: Some(added.clone()),
            })
            .unwrap();
        assert_eq!(app.log.len(), events, "nothing changed");
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["butt_stuff".into()],
                ..Default::default()
            })
            .unwrap();
        assert_eq!(app.log.len(), events, "it has one of that name");
        let mut mine = added.clone();
        mine.name = "Cake Day".into();
        app.call()
            .save_template(SaveTemplateRequest {
                template: Some(mine),
            })
            .unwrap();
        let home = self::home(&mut app);
        let renamed = home.templates.iter().find(|t| t.id == added.id).unwrap();
        assert_eq!(renamed.name, "Cake Day");
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["butt_stuff".into()],
                ..Default::default()
            })
            .unwrap();
        let home = self::home(&mut app);
        assert_eq!(home.templates.len(), before + 2, "added beside Cake Day");

        // Two workouts never share a name (case and spaces aside): saving
        // one under another's is refused, and a new one too.
        let mut clash = renamed.clone();
        clash.name = " BUTT stuff ".into();
        assert!(app
            .call()
            .save_template(SaveTemplateRequest {
                template: Some(clash),
            })
            .is_err());
        let mut fresh = renamed.clone();
        fresh.id = String::new();
        assert!(
            app.call()
                .save_template(SaveTemplateRequest {
                    template: Some(fresh.clone()),
                })
                .is_err(),
            "a copy needs a name of its own"
        );
        fresh.name = "Cake Day 2".into();
        app.call()
            .save_template(SaveTemplateRequest {
                template: Some(fresh),
            })
            .unwrap();
        assert_eq!(self::home(&mut app).templates.len(), before + 3);

        // Deletion of the copy leaves the library untouched.
        app.call()
            .delete_template(DeleteTemplateRequest {
                template_id: renamed.id.clone(),
            })
            .unwrap();
        let listed = app.view().list_template_library().templates;
        assert_eq!(listed.len(), library.len());
    }

    /// The strength slider's starting weights are recorded on the event, and
    /// a lift never done ramps from 60% of its own. A second onboarding
    /// copies nothing more and keeps them.
    #[test]
    fn onboarding_records_the_starting_weights_once() {
        let mut app = App::new();
        app.call()
            .complete_onboarding(CompleteOnboardingRequest {
                unit: WeightUnit::Lb as i32,
                strength: Some(0.5),
                ..Default::default()
            })
            .unwrap();
        let Fact::Onboarded(recorded) = &app.log[0].fact else {
            panic!("onboarding recorded");
        };
        assert!(recorded
            .starting_weights
            .iter()
            .any(|w| w.exercise == "squat" && w.weight_lb == 180.0));

        let squat = plan(&app, "squat");
        assert_eq!(squat.weight, 110.0, "60% of 180, loadable");
        assert_eq!(squat.reasons[0].before, 180.0);

        let again = onboard(&mut app, WeightUnit::Lb);
        assert_eq!(again.templates.len(), 2);
        assert_eq!(plan(&app, "squat").weight, 110.0);
    }

    /// An assistant that sets the program during setup keeps its workouts,
    /// and the slider's starting weights are still recorded.
    #[test]
    fn onboarding_after_an_assistant_set_the_program() {
        let mut app = App::new();
        let mut program = (*app.account.program).clone();
        program.workouts = vec![schlift_core::program::WorkoutDef {
            id: "upper_a".into(),
            name: "Upper A".into(),
            exercises: vec!["bench_press".into(), "overhead_press".into()],
            rotation: true,
            notes: String::new(),
            groups: vec![],
            lifts: Default::default(),
        }];
        let set = app
            .call()
            .set_program(SetProgramRequest {
                program_json: program.to_json(),
                note: "from the bot".into(),
                author: "mcp:test".into(),
                ..Default::default()
            })
            .unwrap();
        assert!(set.problems.iter().all(|p| !p.error), "{:?}", set.problems);

        app.call()
            .complete_onboarding(CompleteOnboardingRequest {
                unit: WeightUnit::Lb as i32,
                strength: Some(0.5),
                library_ids: vec!["stronglifts_a".into()],
            })
            .unwrap();
        let home = app.view().home();
        assert!(home.onboarded);
        let names: Vec<&str> = home.templates.iter().map(|t| t.name.as_str()).collect();
        assert_eq!(names, vec!["Upper A"], "the library pick is not added");
        let Fact::Onboarded(recorded) = &app.log.last().unwrap().fact else {
            panic!("onboarding recorded");
        };
        assert!(recorded
            .starting_weights
            .iter()
            .any(|w| w.exercise == "squat" && w.weight_lb == 180.0));
    }

    /// A kilogram user's weights land on the kilogram grid.
    #[test]
    fn a_kg_user_gets_kg_loadable_weights() {
        let mut app = App::new();
        app.call()
            .complete_onboarding(CompleteOnboardingRequest {
                unit: WeightUnit::Kg as i32,
                strength: Some(0.5),
                ..Default::default()
            })
            .unwrap();
        let kg = schlift_core::weight_units::pounds_to_kg(plan(&app, "squat").weight);
        let on_grid = ((kg - 20.0) / 2.5 - ((kg - 20.0) / 2.5).round()).abs() < 0.01;
        assert!(on_grid, "the ramp opens at a loadable kg value: {kg} kg");
    }
}

mod templates {
    use super::*;

    pub(super) fn template(name: &str, exercises: &[&str]) -> WorkoutTemplate {
        WorkoutTemplate {
            name: name.to_string(),
            exercises: exercises.iter().map(|e| e.to_string()).collect(),
            ..Default::default()
        }
    }

    #[test]
    fn save_edit_reorder_delete() {
        let mut app = App::new();

        let saved = app
            .call()
            .save_template(SaveTemplateRequest {
                template: Some(template("Arms", &["barbell_curl", "skull_crusher"])),
            })
            .unwrap()
            .template
            .unwrap();
        assert!(!saved.id.is_empty());

        // Edit keeps the id and order.
        let mut edited = saved.clone();
        edited.exercises.push("hammer_curl".to_string());
        let edited = app
            .call()
            .save_template(SaveTemplateRequest {
                template: Some(edited),
            })
            .unwrap()
            .template
            .unwrap();
        assert_eq!(edited.id, saved.id);
        assert_eq!(edited.exercises.len(), 3);

        let second = app
            .call()
            .save_template(SaveTemplateRequest {
                template: Some(template("Legs", &["squat"])),
            })
            .unwrap()
            .template
            .unwrap();

        // Reorder: Legs first.
        app.call()
            .reorder_templates(ReorderTemplatesRequest {
                template_ids: vec![second.id.clone(), saved.id.clone()],
                ..Default::default()
            })
            .unwrap();
        let listed = home(&mut app).templates;
        assert_eq!(listed[0].name, "Legs");
        assert_eq!(listed[1].name, "Arms");

        app.call()
            .delete_template(DeleteTemplateRequest {
                template_id: saved.id.clone(),
            })
            .unwrap();
        assert_eq!(home(&mut app).templates.len(), 1);
    }

    /// Ending a workout started from no template offers its lifts as a new
    /// one. Started from a template there is no offer, done as planned or
    /// not (here only the squat of two); nor with nothing done.
    #[test]
    fn ending_offers_a_new_template_only_when_started_from_none() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let legs = app
            .call()
            .save_template(SaveTemplateRequest {
                template: Some(template("Legs", &["squat", "calf_raise"])),
            })
            .unwrap()
            .template
            .unwrap();
        let end = |app: &mut App, template_id: &str, done: &[&str]| {
            let started = app
                .call()
                .start_workout(StartWorkoutRequest {
                    template_id: template_id.to_string(),
                    exercises: if template_id.is_empty() {
                        vec!["squat".to_string()]
                    } else {
                        vec![]
                    },
                    ..Default::default()
                })
                .unwrap();
            let now = app.now_ms;
            for exercise in done {
                let set = started
                    .proposed_sets
                    .iter()
                    .find(|s| s.exercise == *exercise && !s.warmup)
                    .unwrap()
                    .clone();
                app.call()
                    .append_workout_mutations(AppendWorkoutMutationsRequest {
                        mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                            workout_id: started.id.clone(),
                            proposed_set_id: set.id,
                            actual_reps: set.target_reps,
                            actual_weight: set.target_weight,
                            completed_at_ms: now,
                        }))],
                    })
                    .unwrap();
            }
            app.call()
                .end_workout(EndWorkoutRequest {
                    workout_id: started.id,
                    ended_at_ms: now + 60_000,
                    rating: None,
                })
                .unwrap()
                .template_offer
        };

        assert_eq!(end(&mut app, &legs.id, &["squat"]), None);
        let both = ["calf_raise", "squat"];
        assert_eq!(end(&mut app, &legs.id, &both), None);
        assert_eq!(end(&mut app, &legs.id, &[]), None);
        assert_eq!(end(&mut app, "", &[]), None);

        let offer = end(&mut app, "", &["squat"]).expect("an offer");
        assert_eq!(offer.template_id, "");
        assert_eq!(offer.exercises, vec!["squat".to_string()]);
    }

    #[test]
    fn an_empty_template_is_rejected() {
        let mut app = App::new();
        let err = app
            .call()
            .save_template(SaveTemplateRequest {
                template: Some(template("Empty", &[])),
            })
            .unwrap_err();
        assert!(matches!(err, CoreError::InvalidArgument(_)), "{err:?}");
    }
}

mod the_walk {
    use super::*;

    /// Every rep hit: a rep more at the same weight next time, then past the
    /// top of the range a step up — through the real start, sets and end.
    #[test]
    fn a_hit_climbs_a_rep_then_steps_up() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - DAY);

        let squat = plan(&app, "squat");
        assert_eq!(squat.weight, 200.0, "the last weight");
        assert_eq!(
            squat.reps,
            schlift_core::program::Program::builtin()
                .estimate
                .reps_covered(squat.max, 200.0, squat.sets, false),
            "as many reps as the max covers over the planned sets"
        );
        assert_eq!(kinds(&squat)[1], PlanReasonKind::MaxUp);
        // The program's three sets, as last time.
        assert_eq!(squat.sets, 3);

        let mut reps = Vec::new();
        for n in 0..3 {
            let started = start(&mut app, &["squat"]);
            let d = decision(&started, "squat");
            assert_eq!(
                working(&started.proposed_sets, "squat").len(),
                d.sets as usize
            );
            reps.push((d.weight, d.reps));
            app.now_ms += 3_600_000;
            let from = app.now_ms - 1_800_000;
            let ended = finish(&mut app, &started, |s| s.target_reps, from);
            assert!(plan(&app, "squat").max > d.max, "session {n}");
            app.now_ms = ended + 2 * DAY;
        }
        assert!(
            reps.windows(2)
                .all(|w| w[1].0 > w[0].0 || (w[1].0 == w[0].0 && w[1].1 == w[0].1 + 1)),
            "a rep a session, then a step: {reps:?}"
        );
    }

    /// A miss brings the max back to what the user showed.
    #[test]
    fn a_miss_resets_the_max() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - 3 * DAY);
        let before = plan(&app, "squat").max;
        import_session(&mut app, "squat", 200.0, 7, &[7, 5, 4], NOW - DAY);
        let after = plan(&app, "squat");
        assert_eq!(kinds(&after)[1], PlanReasonKind::MaxFromMiss);
        assert!(after.max < before);
        assert!(after.reps < 7 || after.weight < 200.0);
    }

    /// A dumbbell's weight is one dumbbell's, and it steps by 2.5 lb: a
    /// lift past the top of its range goes up by that, not 5. Each plan
    /// says whether it is done with one dumbbell or a pair.
    #[test]
    fn dumbbells_step_by_two_and_a_half_pounds_each() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let view = |app: &App, exercise| app.view().exercise_plan(exercise);
        assert_eq!(view(&app, "lateral_raise").step, 2.5);
        assert_eq!(view(&app, "squat").step, 5.0);
        import_session(
            &mut app,
            "lateral_raise",
            20.0,
            12,
            &[12, 12, 12],
            NOW - 2 * DAY,
        );
        assert_eq!(plan(&app, "lateral_raise").weight, 22.5, "one step up");
        assert!(
            view(&app, "goblet_squat").one_dumbbell,
            "held in both hands"
        );
        assert!(view(&app, "dumbbell_row").one_dumbbell, "one arm");
        assert!(!view(&app, "dumbbell_bench_press").one_dumbbell, "a pair");
        assert!(!view(&app, "squat").one_dumbbell, "not a dumbbell lift");
    }

    /// Each plan carries the lift's step: the plate pair for a barbell, the
    /// dumbbell rack's step, none for bodyweight.
    #[test]
    fn a_plan_carries_its_lifts_step() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Kg);
        let step = |exercise| app.view().exercise_plan(exercise).step;
        let kg = |lb: f32| (schlift_core::weight_units::pounds_to_kg(lb) * 100.0).round() / 100.0;
        assert_eq!(kg(step("squat")), 2.5);
        assert_eq!(kg(step("dumbbell_row")), 2.0);
        assert_eq!(step("pull_up"), 0.0);
    }

    /// A finished workout's summary carries each lift's estimated max
    /// after it: the progress point's.
    #[test]
    fn the_summary_carries_the_max_after_the_session() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - DAY);
        let started = start(&mut app, &["squat"]);
        finish(&mut app, &started, |s| s.target_reps, NOW + 60_000);
        let point = app.view().get_exercise_progress().exercises[0]
            .points
            .iter()
            .find(|p| p.workout_id == started.id)
            .unwrap()
            .estimated_max;
        let summary = app
            .view()
            .get_workout(GetWorkoutRequest {
                workout_id: started.id.clone(),
            })
            .unwrap()
            .summary
            .unwrap();
        assert!(point > 0.0);
        assert_eq!(summary.exercises[0].estimated_max_after, point);
    }

    /// A re-fired EndWorkout changes nothing.
    #[test]
    fn end_workout_is_idempotent() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - DAY);
        let started = start(&mut app, &["squat"]);
        let ended = finish(&mut app, &started, |s| s.target_reps, NOW + 60_000);
        let once = home(&mut app).plans;
        app.call()
            .end_workout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: ended + 500_000,
                rating: None,
            })
            .unwrap();
        assert_eq!(home(&mut app).plans, once);
        assert_eq!(
            app.view().list_workout_summaries().workouts[0]
                .workout
                .as_ref()
                .unwrap()
                .ended_at_ms,
            ended,
            "the first end stands"
        );
    }

    /// An override is planned as given, its sets kept by the budget, and the
    /// next plan carries on from it.
    #[test]
    fn an_override_is_a_new_start() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 300.0, 6, &[6, 6, 6], NOW - 5 * DAY);
        let shown = app
            .call()
            .set_override(SetOverrideRequest {
                exercise: "squat".to_string(),
                weight: 225.0,
                reps: 5,
                sets: Some(4),
            })
            .unwrap()
            .plan
            .unwrap();
        assert!(shown.overridden);
        let d = shown.decision.unwrap();
        assert_eq!((d.weight, d.reps, d.sets), (225.0, 5, 4));
        assert_eq!(kinds(&d), vec![PlanReasonKind::UserSet]);
        assert_eq!(d.reasons[0].at_ms, NOW);

        app.now_ms += 60_000;
        let started = start(&mut app, &["squat", "bench_press"]);
        let squat = working(&started.proposed_sets, "squat");
        assert_eq!(squat.len(), 4, "the override's sets");
        assert!(squat
            .iter()
            .all(|s| s.target_weight == 225.0 && s.target_reps == 5));
        assert!(started
            .proposed_sets
            .iter()
            .any(|s| s.exercise == "squat" && s.warmup));
        let ended = finish(&mut app, &started, |s| s.target_reps, NOW + 600_000);
        app.now_ms = ended + DAY;
        let next = plan(&app, "squat");
        assert_eq!((next.weight, next.reps), (225.0, 6), "a rep up from it");
        assert_eq!(kinds(&next)[0], PlanReasonKind::RepsUp);
        assert_eq!(next.reasons[0].cause, PlanChangeCause::Hit as i32);
        assert_eq!(kinds(&next)[1], PlanReasonKind::MaxUp);

        // Reps of 0 removes it.
        app.call()
            .set_override(SetOverrideRequest {
                exercise: "squat".to_string(),
                ..Default::default()
            })
            .unwrap();
        assert!(app.account.overrides.is_empty());
    }

    /// Weeks away: the max is cut when the workout is planned.
    #[test]
    fn time_away_cuts_the_max() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - 45 * DAY);
        let d = plan(&app, "squat");
        assert_eq!(
            kinds(&d),
            vec![
                PlanReasonKind::WeightDown,
                PlanReasonKind::MaxUp,
                PlanReasonKind::TimeOff
            ]
        );
        assert_eq!(d.reasons[0].cause, PlanChangeCause::TimeOff as i32);
        assert_eq!(d.reasons[2].days_off, 45);
        assert!((d.max - d.reasons[2].before * 0.8).abs() < 1e-3);
        assert!(d.weight < 200.0);
    }

    /// The progress page's estimated max follows the walk.
    #[test]
    fn progress_shows_the_estimated_max() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 6, &[6, 6, 6], NOW - 3 * DAY);
        import_session(&mut app, "squat", 200.0, 7, &[7, 7, 7], NOW - DAY);
        let progress = app.view().get_exercise_progress();
        let squat = progress
            .exercises
            .iter()
            .find(|e| e.exercise == "squat")
            .unwrap();
        let maxes: Vec<f32> = squat.points.iter().map(|p| p.estimated_max).collect();
        assert_eq!(maxes.len(), 2);
        assert!(maxes[0] > 200.0 && maxes[1] > maxes[0], "{maxes:?}");
        assert_eq!(maxes[1], plan(&app, "squat").max);
    }

    /// A bodyweight lift is marked by its load style, so a pull-up with
    /// added weight still reads as reps; a barbell lift is not marked.
    #[test]
    fn progress_marks_bodyweight_lifts_by_load_style() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "pull_up", 25.0, 8, &[8, 8, 8], NOW - DAY);
        import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
        let progress = app.view().get_exercise_progress();
        let marked = |ex: &str| {
            progress
                .exercises
                .iter()
                .find(|e| e.exercise == ex)
                .unwrap()
                .bodyweight
        };
        assert!(marked("pull_up"), "added weight is still bodyweight");
        assert!(!marked("squat"));
    }

    /// The suggestion turns from the template just trained to the other in
    /// rotation, and says what is still recovering.
    #[test]
    fn the_suggestion_chases_the_deficit() {
        let mut app = App::new();
        let before = onboard(&mut app, WeightUnit::Lb);
        for lift in STRONGLIFTS_A {
            import_session(&mut app, lift, 100.0, 5, &[5, 5, 5], NOW - 10 * DAY);
        }
        let legs = before
            .templates
            .iter()
            .find(|t| t.name == "StrongLifts A")
            .unwrap();
        app.now_ms = NOW - 3_600_000;
        let started = app
            .call()
            .start_workout(StartWorkoutRequest {
                template_id: legs.id.clone(),
                ..Default::default()
            })
            .unwrap();
        finish(&mut app, &started, |s| s.target_reps, NOW - 3_000_000);
        app.now_ms = NOW;

        let after = home(&mut app);
        let suggested = after
            .templates
            .iter()
            .find(|t| t.id == after.suggested_template_id)
            .unwrap();
        assert_ne!(suggested.name, "StrongLifts A", "it was just trained");
        // The squat an hour ago rules quads out, and the reason says so.
        let reason = after.suggestion_reason.clone().expect("a reason");
        assert!(
            reason
                .recovering
                .iter()
                .any(|r| r.key == "quads" && r.hours_remaining > 0),
            "{reason:?}"
        );
        let quads = after.volume.iter().find(|v| v.key == "quads").unwrap();
        assert!(quads.completed_sets_7d > 0.0);
    }
}

mod sets {
    use super::*;

    /// A lift whose rule names no sets does the program's `per_lift`.
    #[test]
    fn sets_are_the_programs() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let d = app
            .view()
            .template_plan(None, &["squat".to_string(), "bench_press".to_string()]);
        let sets: Vec<i32> = d
            .plans
            .iter()
            .filter_map(|p| p.decision.as_ref())
            .map(|d| d.sets)
            .collect();
        assert_eq!(sets, vec![3, 3]);
    }
}

mod recorded {
    use super::*;

    /// Folding a start lays out the decision recorded on it, whatever the
    /// plan would say now: a change to the rules never changes a workout
    /// already started.
    #[test]
    fn a_started_workout_follows_its_recorded_decision() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let recorded = ExerciseDecision {
            exercise: "squat".to_string(),
            sets: 2,
            reps: 7,
            weight: 123.0,
            rest_seconds: 100,
            warmups: false,
            rep_low: 5,
            rep_high: 8,
            max: 170.0,
            ..Default::default()
        };
        assert_ne!(plan(&app, "squat"), recorded);
        let event = Event {
            seq: 0,
            id: Uuid::new_v4().to_string(),
            at_ms: NOW,
            fact: Fact::WorkoutStarted(WorkoutStarted {
                started_at_ms: NOW,
                decisions: vec![recorded.clone()],
                ..Default::default()
            }),
        };
        app.account.apply(&event).unwrap();
        app.log.push(event.clone());

        let state = app
            .view()
            .get_workout(GetWorkoutRequest {
                workout_id: event.id.clone(),
            })
            .unwrap();
        let sets: Vec<(f32, i32, i32)> = state
            .proposed_sets
            .iter()
            .map(|s| (s.target_weight, s.target_reps, s.rest_seconds))
            .collect();
        assert_eq!(sets, vec![(123.0, 7, 100); 2]);
        assert_eq!(state.exercise_logs[0].decision, Some(recorded));
    }
}

mod weight_log {
    use super::*;

    /// A preview answers with the workout as the adjust would leave it, and
    /// leaves the workout as it is: nothing recorded, nothing moved.
    #[test]
    fn previewing_an_adjust_changes_nothing() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let before = app.view().workout_response(&started.id).unwrap();
        let events = app.log.len();
        let request = AdjustExerciseWeightRequest {
            workout_id: started.id.clone(),
            exercise: "squat".to_string(),
            working_weight: 200.0,
            ..Default::default()
        };

        let preview = app.view().preview_adjust_exercise(request.clone()).unwrap();
        assert_eq!(app.log.len(), events, "nothing is recorded");
        assert_eq!(
            app.view().workout_response(&started.id).unwrap(),
            before,
            "the workout is as it was"
        );

        // It is what the adjust itself gives, set for set (the ids of sets
        // made new differ: a preview has no event to name them after).
        let after = apply(&mut app, Mutation::AdjustExerciseWeight(request));
        let weights = |r: &GetWorkoutResponse| -> Vec<(bool, f32, i32)> {
            r.proposed_sets
                .iter()
                .map(|s| (s.warmup, s.target_weight, s.target_reps))
                .collect()
        };
        assert_eq!(weights(&preview), weights(&after));
        assert_ne!(weights(&preview), weights(&before));
    }

    fn apply(app: &mut App, m: Mutation) -> GetWorkoutResponse {
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(m)],
            })
            .unwrap()
            .workout_state
            .unwrap()
    }

    fn complete(set: &ProposedSet, reps: i32, t: i64) -> Mutation {
        Mutation::CompleteSet(CompleteSetRequest {
            workout_id: set.workout_id.clone(),
            proposed_set_id: set.id.clone(),
            actual_reps: reps,
            actual_weight: set.target_weight,
            completed_at_ms: t,
        })
    }

    /// Fewer reps on a ramp set never plan heavier, whatever was answered
    /// before it: a set short of its reps caps the max an answer implied.
    #[test]
    fn fewer_reps_on_a_rung_never_plan_heavier() {
        // Every way to answer a full rung (a bare completion no longer climbs
        // on its own — the rung waits for one of these).
        let answers = [
            (RepsLeft::TwoToFour, 0.0),
            (RepsLeft::FivePlus, 0.0),
            (RepsLeft::Unspecified, 40.0),
        ];
        for (reps_left, jump_lb) in answers {
            let mut app = App::new();
            onboard(&mut app, WeightUnit::Lb);
            let started = start(&mut app, &["squat"]);
            let rung1 = started.proposed_sets[0].clone();
            let state = apply(&mut app, complete(&rung1, 5, NOW + 100_000));
            if reps_left != RepsLeft::Unspecified || jump_lb > 0.0 {
                apply(
                    &mut app,
                    Mutation::AnswerRung(AnswerRungRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: rung1.id.clone(),
                        reps_left: reps_left as i32,
                        jump_lb,
                    }),
                );
            }
            let state = app.view().workout_response(&started.id).unwrap_or(state);
            let rung2 = state
                .proposed_sets
                .iter()
                .find(|s| s.calibration && s.id != rung1.id)
                .unwrap()
                .clone();
            let state = apply(&mut app, complete(&rung2, 5, NOW + 300_000));
            let done = state
                .completed_sets
                .iter()
                .find(|c| c.proposed_set_id == rung2.id)
                .unwrap()
                .clone();
            let mut last = f32::INFINITY;
            for reps in (0..5).rev() {
                let state = apply(
                    &mut app,
                    Mutation::EditCompletedSet(EditCompletedSetRequest {
                        workout_id: started.id.clone(),
                        completed_set_id: done.id.clone(),
                        actual_reps: reps,
                        actual_weight: done.actual_weight,
                    }),
                );
                let done_ids: Vec<&str> = state
                    .completed_sets
                    .iter()
                    .map(|c| c.proposed_set_id.as_str())
                    .collect();
                let next = state
                    .proposed_sets
                    .iter()
                    .find(|s| {
                        s.exercise == "squat" && !s.warmup && !done_ids.contains(&s.id.as_str())
                    })
                    .unwrap()
                    .target_weight;
                assert!(
                    next <= last,
                    "{reps_left:?} +{jump_lb}: {reps} reps plans {next}, more than {last}"
                );
                last = next;
            }
        }
    }

    fn causes(state: &GetWorkoutResponse) -> Vec<WeightChangeCause> {
        state.exercise_logs[0]
            .changes
            .iter()
            .map(|c| WeightChangeCause::try_from(c.cause).unwrap())
            .collect()
    }

    /// Every cause, through the real calls: the ramp's next rung, its
    /// settling, the user's own change and a fixed set.
    #[test]
    fn every_change_is_logged_with_its_cause() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let rung1 = started.proposed_sets[0].clone();
        assert!(rung1.calibration);
        apply(&mut app, complete(&rung1, 5, NOW + 100_000));
        let state = apply(
            &mut app,
            Mutation::AnswerRung(AnswerRungRequest {
                workout_id: started.id.clone(),
                proposed_set_id: rung1.id.clone(),
                reps_left: RepsLeft::FivePlus as i32,
                jump_lb: 0.0,
            }),
        );
        assert_eq!(causes(&state), vec![WeightChangeCause::CalibrationStep]);
        let rung2 = state.proposed_sets[1].clone();
        let state = apply(&mut app, complete(&rung2, 3, NOW + 300_000));
        assert_eq!(
            causes(&state),
            vec![
                WeightChangeCause::CalibrationStep,
                WeightChangeCause::CalibrationSettled
            ]
        );
        let first = working(&state.proposed_sets, "squat")[0].clone();
        apply(&mut app, complete(&first, first.target_reps, NOW + 500_000));
        let state = apply(
            &mut app,
            Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
                workout_id: started.id.clone(),
                exercise: "squat".to_string(),
                working_weight: 40.0,
                target_reps: 0,
                ..Default::default()
            }),
        );
        let done = state
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == first.id)
            .unwrap()
            .clone();
        let state = apply(
            &mut app,
            Mutation::EditCompletedSet(EditCompletedSetRequest {
                workout_id: started.id.clone(),
                completed_set_id: done.id.clone(),
                actual_reps: done.actual_reps,
                actual_weight: done.actual_weight - 5.0,
            }),
        );
        assert_eq!(
            causes(&state),
            vec![
                WeightChangeCause::CalibrationStep,
                WeightChangeCause::CalibrationSettled,
                WeightChangeCause::UserAdjust,
                WeightChangeCause::Correction,
            ]
        );
        let changes = &state.exercise_logs[0].changes;
        assert_eq!(changes[2].after, 40.0);
        assert_eq!(changes[2].at_ms, NOW, "the event's time");
        assert_eq!(changes[3].from_set_id, first.id);
    }

    /// The app adds a lift through the batch, as the watch's intents come:
    /// it is planned there and lands in the workout with its decision.
    #[test]
    fn a_lift_added_through_the_batch_is_planned() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let workout_id = started.workout.unwrap().id;
        let state = apply(
            &mut app,
            Mutation::AddExercises(AddExercisesRequest {
                workout_id,
                exercises: vec!["barbell_curl".to_string()],
            }),
        );
        assert!(state
            .proposed_sets
            .iter()
            .any(|s| s.exercise == "barbell_curl"));
        assert!(state
            .exercise_logs
            .iter()
            .any(|l| l.decision.as_ref().unwrap().exercise == "barbell_curl"));
    }
}

mod calibration {
    use super::*;

    /// A weight given before the ramp starts ("test me from X"): the
    /// ramp's first set moves to X and the ramp goes on from there.
    #[test]
    fn a_weight_given_up_front_starts_the_ramp_there() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let state = app
            .call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(Mutation::AdjustExerciseWeight(
                    AdjustExerciseWeightRequest {
                        workout_id: started.id.clone(),
                        exercise: "squat".to_string(),
                        working_weight: 135.0,
                        ..Default::default()
                    },
                ))],
            })
            .unwrap()
            .workout_state
            .unwrap();
        let squat: Vec<&ProposedSet> = state
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == "squat" && !s.cancelled)
            .collect();
        assert_eq!(squat.len(), 1, "still the one rung");
        assert!(squat[0].calibration, "still ramping");
        assert_eq!(squat[0].target_weight, 135.0);
    }

    /// A never-done lift's ramp asks for a weight until it is started or
    /// a rung of it is done; a lift with no ramp never asks.
    #[test]
    fn a_ramp_asks_for_a_weight_until_it_is_started() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat", "pull_up"]);
        let rung1 = started.proposed_sets[0].clone();
        let batch = |app: &mut App, m: Mutation| {
            app.call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![mutation(m)],
                })
                .unwrap()
                .workout_state
                .unwrap()
        };
        let state = app
            .view()
            .get_workout(GetWorkoutRequest {
                workout_id: started.id.clone(),
            })
            .unwrap();
        assert_eq!(state.first_time_set_ids, vec![rung1.id.clone()]);
        let state = batch(
            &mut app,
            Mutation::StartSet(StartSetRequest {
                workout_id: started.id.clone(),
                proposed_set_id: rung1.id.clone(),
                started_at_ms: NOW + 10_000,
            }),
        );
        assert!(state.first_time_set_ids.is_empty(), "started: tested");
        let state = batch(
            &mut app,
            Mutation::CompleteSet(CompleteSetRequest {
                workout_id: started.id.clone(),
                proposed_set_id: rung1.id.clone(),
                actual_reps: 5,
                actual_weight: rung1.target_weight,
                completed_at_ms: NOW + 60_000,
            }),
        );
        assert!(state.first_time_set_ids.is_empty(), "a rung done");
    }

    #[test]
    fn bodyweight_never_calibrates() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["pull_up"]);
        let d = decision(&started, "pull_up");
        assert_eq!(started.proposed_sets.len(), d.sets as usize);
        assert!(started.proposed_sets.iter().all(|s| !s.calibration));
        assert_eq!(d.reps, 5, "the bottom of the range");
    }

    /// The whole ramp through the real calls: a full rung climbs, a miss
    /// gives the max and the working sets follow from it, and once ended
    /// the lift's next plan carries on from that max.
    #[test]
    fn the_ramp_finds_a_max_and_the_next_plan_follows() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat", "crunch"]);
        let rung1 = started.proposed_sets[0].clone();
        assert_eq!(rung1.target_weight, 45.0, "no starting weight: the bar");
        let complete = |set: &ProposedSet, at: i64, reps: i32| {
            mutation(Mutation::CompleteSet(CompleteSetRequest {
                workout_id: set.workout_id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: reps,
                actual_weight: set.target_weight,
                completed_at_ms: at,
            }))
        };
        let state = app
            .call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![
                    complete(&rung1, NOW + 100_000, 5),
                    mutation(Mutation::AnswerRung(AnswerRungRequest {
                        workout_id: rung1.workout_id.clone(),
                        proposed_set_id: rung1.id.clone(),
                        reps_left: RepsLeft::FivePlus as i32,
                        jump_lb: 0.0,
                    })),
                ],
            })
            .unwrap()
            .workout_state
            .unwrap();
        assert_eq!(
            state.completed_sets[0].rest_until_ms,
            NOW + 130_000,
            "easy rests 30 s"
        );
        let rung2 = state.proposed_sets[1].clone();
        assert!(rung2.calibration);
        assert_eq!(rung2.target_weight, 50.0);
        assert_eq!(state.proposed_sets[2].exercise, "crunch".to_string());

        let state = app
            .call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![complete(&rung2, NOW + 300_000, 3)],
            })
            .unwrap()
            .workout_state
            .unwrap();
        let squat = working(&state.proposed_sets, "squat");
        assert_eq!(squat.len(), decision(&started, "squat").sets as usize);
        let mut done: Vec<WorkoutMutation> = squat
            .iter()
            .enumerate()
            .map(|(n, s)| complete(s, NOW + 600_000 + 200_000 * n as i64, s.target_reps))
            .collect();
        done.push(mutation(Mutation::EndWorkout(EndWorkoutRequest {
            workout_id: started.id.clone(),
            ended_at_ms: NOW + 2_500_000,
            rating: None,
        })));
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest { mutations: done })
            .unwrap();

        app.now_ms = NOW + DAY;
        let next = plan(&app, "squat");
        assert!(!next.calibration, "found: no more ramps");
        assert!(kinds(&next).contains(&PlanReasonKind::MaxUp));
        assert!(
            next.max > 50.0 * (1.0 + 3.0 / 30.0),
            "above what the rung showed"
        );
        let shown = app.view().exercise_plan("squat");
        assert_eq!(shown.last_performed_at_ms, NOW + 2_500_000);
    }

    /// The ramp's question through the batch, as the phone and the watch
    /// send it: answered 0–1 the ramp ends there, the working sets follow
    /// from the max with the answer's reserve, an answer to it again is
    /// ignored, and the walk afterwards reads the same max. The replay
    /// (App's drop) rebuilds it all.
    #[test]
    fn an_answer_settles_the_ramp_and_the_walk_reads_it() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let rung1 = started.proposed_sets[0].clone();
        let batch = |app: &mut App, m: Mutation| {
            app.call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![mutation(m)],
                })
                .unwrap()
                .workout_state
                .unwrap()
        };
        let done = |set: &ProposedSet, reps: i32| {
            Mutation::CompleteSet(CompleteSetRequest {
                workout_id: set.workout_id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: reps,
                actual_weight: set.target_weight,
                completed_at_ms: 0,
            })
        };
        let answer = |set: &ProposedSet, reps_left: RepsLeft| {
            Mutation::AnswerRung(AnswerRungRequest {
                workout_id: set.workout_id.clone(),
                proposed_set_id: set.id.clone(),
                reps_left: reps_left as i32,
                jump_lb: 0.0,
            })
        };
        let state = batch(&mut app, done(&rung1, 5));
        assert_eq!(state.rung_question_set_id, rung1.id);
        assert_eq!(
            state.proposed_sets.len(),
            1,
            "nothing loads until it is answered"
        );
        // Easy (5+): the answer loads the next rung.
        let state = batch(&mut app, answer(&rung1, RepsLeft::FivePlus));
        let rung2 = state.proposed_sets[1].clone();
        assert!(rung2.calibration, "the next rung loaded");
        assert!(
            state.rung_question_set_id.is_empty(),
            "the question is closed"
        );
        let state = batch(&mut app, done(&rung2, 5));
        assert_eq!(state.rung_question_set_id, rung2.id);
        let state = batch(&mut app, answer(&rung2, RepsLeft::ZeroToOne));
        let squat = working(&state.proposed_sets, "squat");
        assert_eq!(squat.len(), decision(&started, "squat").sets as usize);
        let stale = batch(&mut app, answer(&rung2, RepsLeft::FivePlus));
        assert_eq!(
            working(&stale.proposed_sets, "squat"),
            squat,
            "answered: ignored"
        );
        batch(
            &mut app,
            Mutation::EndWorkout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: NOW + 400_000,
                rating: None,
            }),
        );

        // Ended before the working sets: the max holds at what the ramp
        // found, rung 2 with half a rep in reserve.
        let ramp_max = rung2.target_weight * (1.0 + 5.5 / 30.0);
        app.now_ms = NOW + DAY;
        let next = plan(&app, "squat");
        assert!(!next.calibration);
        assert!(
            (next.max - ramp_max).abs() < 1e-3,
            "{} vs {ramp_max}",
            next.max
        );
    }

    /// Started far too heavy ("test me from X" past the lifter's max): a
    /// rung of 0 reps steps the ramp down a fifth with no question, a 3-rep
    /// rung there settles it, and the walk's max is that rung's, never the
    /// too-heavy one's. The log says it stepped down. The replay (App's
    /// drop) rebuilds it.
    #[test]
    fn an_overshot_ramp_steps_down_and_the_walk_ignores_the_heavy_rung() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let batch = |app: &mut App, m: Mutation| {
            app.call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![mutation(m)],
                })
                .unwrap()
                .workout_state
                .unwrap()
        };
        let done = |set: &ProposedSet, reps: i32| {
            Mutation::CompleteSet(CompleteSetRequest {
                workout_id: set.workout_id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: reps,
                actual_weight: set.target_weight,
                completed_at_ms: 0,
            })
        };
        let state = batch(
            &mut app,
            Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
                workout_id: started.id.clone(),
                exercise: "squat".to_string(),
                working_weight: 200.0,
                ..Default::default()
            }),
        );
        let rung1 = state.proposed_sets[0].clone();
        assert_eq!(rung1.target_weight, 200.0);
        let state = batch(&mut app, done(&rung1, 0));
        assert!(state.rung_question_set_id.is_empty(), "a miss: no question");
        let rung2 = state.proposed_sets[1].clone();
        assert!(rung2.calibration, "the ramp goes on");
        assert_eq!(rung2.target_weight, 160.0, "a fifth lighter");
        let state = batch(&mut app, done(&rung2, 3));
        let squat = working(&state.proposed_sets, "squat");
        assert_eq!(squat.len(), decision(&started, "squat").sets as usize);
        let changes: Vec<(i32, f32, f32)> = state
            .exercise_logs
            .iter()
            .flat_map(|l| l.changes.iter())
            .filter(|c| c.cause != WeightChangeCause::UserAdjust as i32)
            .map(|c| (c.cause, c.before, c.after))
            .collect();
        assert_eq!(
            changes[0],
            (WeightChangeCause::CalibrationStep as i32, 200.0, 160.0),
            "a step down: after under before"
        );
        batch(
            &mut app,
            Mutation::EndWorkout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: NOW + 400_000,
                rating: None,
            }),
        );
        let ramp_max = 160.0 * (1.0 + 3.0 / 30.0);
        app.now_ms = NOW + DAY;
        let next = plan(&app, "squat");
        assert!(!next.calibration);
        assert!(
            (next.max - ramp_max).abs() < 1e-3,
            "{} vs {ramp_max}",
            next.max
        );
    }

    /// A specific jump through the batch: the next rung is the rung plus
    /// it, the ramp goes on, a second answer is ignored, and the walk
    /// counts the jumped rung's max with the usual rep in reserve. The
    /// replay (App's drop) rebuilds it.
    #[test]
    fn a_jump_climbs_the_ramp_and_the_walk_reads_it() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let rung1 = started.proposed_sets[0].clone();
        let batch = |app: &mut App, m: Mutation| {
            app.call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![mutation(m)],
                })
                .unwrap()
                .workout_state
                .unwrap()
        };
        let jump = |set: &ProposedSet, reps_left: RepsLeft, jump_lb: f32| {
            Mutation::AnswerRung(AnswerRungRequest {
                workout_id: set.workout_id.clone(),
                proposed_set_id: set.id.clone(),
                reps_left: reps_left as i32,
                jump_lb,
            })
        };
        let state = batch(
            &mut app,
            Mutation::CompleteSet(CompleteSetRequest {
                workout_id: rung1.workout_id.clone(),
                proposed_set_id: rung1.id.clone(),
                actual_reps: rung1.target_reps,
                actual_weight: rung1.target_weight,
                completed_at_ms: 0,
            }),
        );
        assert_eq!(state.rung_question_set_id, rung1.id);
        let both = batch(&mut app, jump(&rung1, RepsLeft::FivePlus, 50.0));
        assert_eq!(both.rung_question_set_id, rung1.id, "both: ignored");
        let state = batch(&mut app, jump(&rung1, RepsLeft::Unspecified, 50.0));
        assert!(state.rung_question_set_id.is_empty());
        let rung2 = &state.proposed_sets[1];
        assert!(rung2.calibration, "the ramp goes on");
        assert_eq!(rung2.target_weight, rung1.target_weight + 50.0);
        let stale = batch(&mut app, jump(&rung1, RepsLeft::Unspecified, 20.0));
        assert_eq!(
            stale.proposed_sets, state.proposed_sets,
            "answered: ignored"
        );
        batch(
            &mut app,
            Mutation::EndWorkout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: NOW + 400_000,
                rating: None,
            }),
        );

        // Ended after the jumped rung: its max, one rep in reserve.
        let ramp_max = rung1.target_weight * (1.0 + 6.0 / 30.0);
        app.now_ms = NOW + DAY;
        let next = plan(&app, "squat");
        assert!(
            (next.max - ramp_max).abs() < 1e-3,
            "{} vs {ramp_max}",
            next.max
        );
    }
}

mod batches {
    use super::*;

    /// Removing a lift mid-session is stopping early: the max holds.
    #[test]
    fn removing_an_exercise_mid_session_holds_the_max() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(
            &mut app,
            "lateral_raise",
            20.0,
            10,
            &[10, 10, 10],
            NOW - DAY,
        );
        let before = plan(&app, "lateral_raise");
        let started = start(&mut app, &["lateral_raise"]);
        let first = working(&started.proposed_sets, "lateral_raise")[0].clone();
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![
                    mutation(Mutation::CompleteSet(CompleteSetRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: first.id.clone(),
                        actual_reps: first.target_reps,
                        actual_weight: first.target_weight,
                        completed_at_ms: NOW + 100_000,
                    })),
                    mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
                        workout_id: started.id.clone(),
                        exercise: "lateral_raise".to_string(),
                    })),
                ],
            })
            .unwrap();
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(Mutation::EndWorkout(EndWorkoutRequest {
                    workout_id: started.id.clone(),
                    ended_at_ms: NOW + 200_000,
                    rating: None,
                }))],
            })
            .unwrap();
        let after = plan(&app, "lateral_raise");
        assert_eq!(kinds(&after)[1], PlanReasonKind::Held);
        assert_eq!(after.reasons[0].cause, PlanChangeCause::StoppedEarly as i32);
        assert_eq!(after.max, before.max);
    }

    /// A mutation that can never apply must be consumed, not retried: one
    /// poison mutation would otherwise wedge every completion queued
    /// behind it, permanently.
    #[test]
    fn a_poison_mutation_is_skipped_and_the_rest_of_the_batch_applies() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["lateral_raise"]);
        let first_set = started.proposed_sets[0].id.clone();

        let response = app
            .call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![
                    // Rejected by the weight range check.
                    mutation(Mutation::AdjustExerciseWeight(
                        AdjustExerciseWeightRequest {
                            workout_id: started.id.clone(),
                            exercise: "lateral_raise".to_string(),
                            working_weight: -50.0,
                            target_reps: 0,
                            ..Default::default()
                        },
                    )),
                    mutation(Mutation::CompleteSet(CompleteSetRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: first_set.clone(),
                        actual_reps: 10,
                        actual_weight: 20.0,
                        completed_at_ms: 1_100,
                    })),
                ],
            })
            .unwrap();

        let state = response.workout_state.unwrap();
        assert_eq!(state.completed_sets.len(), 1);
        assert!(state.proposed_sets.iter().all(|s| s.target_weight >= 0.0));
    }
}

mod lifting {
    use super::*;

    /// A fresh read of the workout.
    fn read(app: &mut App, workout_id: &str) -> GetWorkoutResponse {
        app.view()
            .get_workout(GetWorkoutRequest {
                workout_id: workout_id.to_string(),
            })
            .unwrap()
    }

    /// Start → LIFTING survives a round trip through the database, and the
    /// Done that ends it keeps the start.
    #[test]
    fn a_started_set_is_lifting_and_its_done_keeps_the_start() {
        let mut app = App::new();
        let started = app
            .call()
            .start_workout(StartWorkoutRequest {
                name: "Lift".to_string(),
                started_at_ms: 1_000,
                exercises: vec!["squat".to_string()],
                ..Default::default()
            })
            .unwrap();
        let workout_id = started.workout.as_ref().unwrap().id.clone();
        let set = started
            .proposed_sets
            .iter()
            .find(|s| !s.warmup && !s.cancelled)
            .or_else(|| started.proposed_sets.first())
            .unwrap()
            .clone();

        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(workout_mutation::Mutation::StartSet(
                    StartSetRequest {
                        workout_id: workout_id.clone(),
                        proposed_set_id: set.id.clone(),
                        started_at_ms: 1_100,
                    },
                ))],
            })
            .unwrap();

        let lifting = read(&mut app, &workout_id);
        let snap = lifting.state_snapshot.unwrap();
        assert_eq!(
            snap.state,
            WorkoutState::Lifting as i32,
            "persisted and reloaded"
        );
        assert_eq!(snap.display_set.unwrap().id, set.id);
        assert_eq!(snap.lifting_started_at_ms, 1_100);

        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(workout_mutation::Mutation::CompleteSet(
                    CompleteSetRequest {
                        workout_id: workout_id.clone(),
                        proposed_set_id: set.id.clone(),
                        actual_reps: set.target_reps,
                        actual_weight: set.target_weight,
                        completed_at_ms: 1_140,
                    },
                ))],
            })
            .unwrap();

        let done = read(&mut app, &workout_id);
        let row = done
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == set.id)
            .expect("done");
        assert_eq!(
            row.started_at_ms, 1_100,
            "the start is kept on the done set"
        );
        assert_ne!(
            done.state_snapshot.unwrap().state,
            WorkoutState::Lifting as i32,
            "Done ends the lifting"
        );
        assert!(done.workout.unwrap().lifting_set_id.is_empty());
    }

    /// The heart rate gathered so far stays with the workout through the
    /// set changes after it, and through one that is refused.
    #[test]
    fn heart_rate_stays_through_set_changes() {
        let mut app = App::new();
        let started = start(&mut app, &["squat"]);
        let start_ms = started.workout.as_ref().unwrap().started_at_ms;
        let samples: Vec<WorkoutHeartRatePoint> = (0..3)
            .map(|i| WorkoutHeartRatePoint {
                sampled_at_ms: start_ms + 1_000 + i,
                bpm: 120.0,
            })
            .collect();
        app.call().record_heart_rate(&started.id, &samples).unwrap();
        // A set that does not exist: the change is dropped.
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: "no such set".into(),
                    actual_reps: 5,
                    ..Default::default()
                }))],
            })
            .unwrap();
        finish(&mut app, &started, |s| s.target_reps, NOW);
        let kept = app
            .view()
            .get_workout_heart_rate(GetWorkoutHeartRateRequest {
                workout_id: started.id.clone(),
            })
            .unwrap()
            .samples;
        assert_eq!(kept, samples);
    }
}

mod the_log {
    use super::*;
    use prost::Message;

    /// A write that fails records nothing and changes nothing.
    #[test]
    fn a_refused_write_leaves_no_trace() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Kg);
        let before = app.account.clone();
        let err = app
            .call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["butt_stuff".into(), "nope".into()],
                ..Default::default()
            })
            .unwrap_err();
        assert!(matches!(err, CoreError::InvalidArgument(_)));
        assert_eq!(app.account, before, "not even the valid half");
        assert_eq!(
            app.log.len(),
            3,
            "only the onboarding (with its rules, then the built-in ones)"
        );
    }

    /// The app's way in: method name and proto bytes, both ways.
    #[test]
    fn calls_by_name_with_proto_bytes() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let template_id = app.account.program.workouts[0].id.clone();
        let mut call = app.call();
        let bytes = schlift_core::api::call(
            &mut call,
            "StartWorkout",
            &StartWorkoutRequest {
                template_id,
                ..Default::default()
            }
            .encode_to_vec(),
        )
        .unwrap();
        let started = StartWorkoutResponse::decode(bytes.as_slice()).unwrap();
        assert_eq!(
            started.workout.unwrap().id,
            call.events[0].id,
            "the event's id"
        );
        assert_eq!(call.events.len(), 1);

        let home = GetHomeResponse::decode(
            schlift_core::api::call(&mut call, "GetHome", &[])
                .unwrap()
                .as_slice(),
        )
        .unwrap();
        assert_eq!(home.active_workout_id, started.id);
        assert_eq!(call.events.len(), 1, "reads record nothing");

        assert!(matches!(
            schlift_core::api::call(&mut call, "Nope", &[]),
            Err(CoreError::InvalidArgument(_))
        ));
    }

    /// Ending a workout clears the active one and is recorded once.
    #[test]
    fn ending_clears_the_active_workout() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = app
            .call()
            .start_workout(StartWorkoutRequest {
                exercises: vec!["pull_up".to_string()],
                ..Default::default()
            })
            .unwrap();
        assert_eq!(
            app.view().get_active_workout().workout.unwrap().id,
            started.id
        );
        app.call()
            .end_workout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: 0,
                rating: None,
            })
            .unwrap();
        assert!(app.view().get_active_workout().workout.is_none());
        let finished = app.view().list_workout_summaries().workouts;
        assert_eq!(finished.len(), 1);
        assert_eq!(
            finished[0].workout.as_ref().unwrap().ended_at_ms,
            NOW,
            "ended at the event's time"
        );
    }
}

mod starting_weights {
    use super::*;

    /// What the setup slider shows at a step is exactly what onboarding at
    /// that strength records.
    #[test]
    fn the_slider_shows_what_onboarding_records() {
        for (unit, step) in [
            (WeightUnit::Lb, 0),
            (WeightUnit::Kg, 37),
            (WeightUnit::Lb, 100),
        ] {
            let mut app = App::new();
            let shown = app
                .view()
                .get_starting_weights(GetStartingWeightsRequest { unit: unit as i32 })
                .unwrap()
                .steps;
            assert_eq!(shown.len(), 101);
            app.call()
                .complete_onboarding(CompleteOnboardingRequest {
                    unit: unit as i32,
                    strength: Some(step as f32 / 100.0),
                    ..Default::default()
                })
                .unwrap();
            for w in &shown[step].weights {
                assert_eq!(
                    app.account.starting_weights.get(&w.exercise),
                    Some(&w.weight_lb),
                    "{:?} at {step}",
                    w.exercise
                );
            }
        }
    }
}

mod rotation {
    use super::*;

    /// The workout of library entry `id`: the one of its name.
    fn by_library(home: &GetHomeResponse, id: &str) -> WorkoutTemplate {
        let entry = schlift_core::template_library::library()
            .iter()
            .find(|e| e.id == id)
            .unwrap();
        home.templates
            .iter()
            .find(|t| t.name == entry.name)
            .cloned()
            .unwrap()
    }

    /// The workouts picked at onboarding are the rotation; a library
    /// template added later and one the user makes are reserves unless
    /// saved otherwise.
    #[test]
    fn onboarding_fills_the_rotation_and_later_ones_are_reserves() {
        let mut app = App::new();
        let onboarded = onboard(&mut app, WeightUnit::Lb);
        assert!(onboarded.templates.iter().all(|t| t.in_rotation));
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["full_body".into()],
                ..Default::default()
            })
            .unwrap();
        let mine = app
            .call()
            .save_template(SaveTemplateRequest {
                template: Some(WorkoutTemplate {
                    name: "Mine".into(),
                    exercises: vec!["barbell_curl".to_string()],
                    ..Default::default()
                }),
            })
            .unwrap()
            .template
            .unwrap();
        let after = home(&mut app);
        assert!(!by_library(&after, "full_body").in_rotation);
        assert!(!mine.in_rotation);
        assert!(by_library(&after, "stronglifts_a").in_rotation);
        assert!(after.rotation_check.is_some());
    }

    /// The rotation and the reserves, by name, in order.
    fn sections(home: &GetHomeResponse) -> (Vec<String>, Vec<String>) {
        let names = |in_rotation: bool| {
            home.templates
                .iter()
                .filter(|t| t.in_rotation == in_rotation)
                .map(|t| t.name.clone())
                .collect()
        };
        (names(true), names(false))
    }

    fn apply_plan(app: &mut App, plan_id: &str) -> GetHomeResponse {
        app.call()
            .apply_library_plan(ApplyLibraryPlanRequest {
                plan_id: plan_id.into(),
            })
            .unwrap();
        app.view().home()
    }

    /// A plan's rules lay its numbers over each lift's own settings: what
    /// it doesn't say (squat's warmups) the lift keeps.
    #[test]
    fn a_plan_keeps_what_its_rules_leave_out() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let squat = |app: &App| {
            app.account
                .program
                .exercises
                .iter()
                .find(|e| e.key == "squat")
                .unwrap()
                .settings
                .clone()
        };
        assert_eq!(squat(&app).warmups, Some(true));
        apply_plan(&mut app, "stronglifts");
        let after = squat(&app);
        assert_eq!((after.sets, after.warmups), (Some(5), Some(true)));
    }

    /// The library lists the ready-made plans built in.
    #[test]
    fn library_lists_the_plans() {
        let app = App::new();
        let listed = app.view().list_template_library().plans;
        assert_eq!(listed, schlift_core::template_library::plans());
        assert!(listed.iter().any(|p| p.id == "push_pull_legs"));
    }

    /// A ready-made plan becomes the rotation in its order: the entries
    /// the user lacks are added, the old rotation moves to the reserves
    /// (nothing is deleted), and the user's workout of an entry's name is
    /// used, however changed, rather than a second one. The replay (App's drop) rebuilds it all.
    #[test]
    fn applying_a_plan_makes_it_the_main_plan() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["arms".into()],
                ..Default::default()
            })
            .unwrap();
        // Pull, its lifts changed: by its name it stands for the entry.
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["pull".into()],
                ..Default::default()
            })
            .unwrap();
        let mut pull = by_library(&home(&mut app), "pull");
        pull.exercises.truncate(1);
        app.call()
            .save_template(SaveTemplateRequest {
                template: Some(pull.clone()),
            })
            .unwrap();
        let before = home(&mut app).templates.len();

        let home = apply_plan(&mut app, "push_pull_legs");
        assert_eq!(
            sections(&home),
            (
                vec!["Push".into(), "Pull".into(), "Legs".into()],
                vec![
                    "StrongLifts A".into(),
                    "StrongLifts B".into(),
                    "Arms".into()
                ],
            ),
        );
        assert_eq!(home.templates.len(), before + 2, "push and legs added");
        assert_eq!(by_library(&home, "pull").exercises, pull.exercises);
        assert_eq!(home.current_plan_id, "push_pull_legs");
        for had in ["push", "pull", "legs", "arms"] {
            assert!(
                !home.addable_library_ids.iter().any(|id| id == had),
                "{had} is not offered again"
            );
        }
        assert!(!home.addable_library_ids.is_empty());
        let mine = home.templates.iter().find(|t| t.id == pull.id).unwrap();
        assert!(mine.in_rotation, "the user's own copy is used");

        // Back to StrongLifts: nothing added, the user's A and B go first
        // and PPL moves to the reserves ahead of Arms.
        let count = home.templates.len();
        let events = app.log.len();
        let home = apply_plan(&mut app, "stronglifts");
        assert_eq!(home.templates.len(), count);
        assert_eq!(
            app.log.len(),
            events + 2,
            "one program edit, and StrongLifts' rules back"
        );
        assert_eq!(home.current_plan_id, "stronglifts");
        assert_eq!(
            sections(&home),
            (
                vec!["StrongLifts A".into(), "StrongLifts B".into()],
                vec!["Push".into(), "Pull".into(), "Legs".into(), "Arms".into()],
            ),
        );
    }

    /// An unknown plan records nothing.
    #[test]
    fn applying_an_unknown_plan_fails() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let events = app.log.len();
        let err = app
            .call()
            .apply_library_plan(ApplyLibraryPlanRequest {
                plan_id: "nope".into(),
            })
            .unwrap_err();
        assert!(matches!(err, CoreError::NotFound(_)), "{err:?}");
        assert_eq!(app.log.len(), events);
    }

    /// Putting a copy in rotation (or out) is one program edit; saving it
    /// unchanged again records nothing.
    #[test]
    fn rotation_is_saved_on_the_copy() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["full_body".into()],
                ..Default::default()
            })
            .unwrap();
        let mut shown = by_library(&home(&mut app), "full_body");
        assert!(!shown.in_rotation);
        shown.in_rotation = true;
        let events = app.log.len();
        let saved = app
            .call()
            .save_template(SaveTemplateRequest {
                template: Some(shown.clone()),
            })
            .unwrap()
            .template
            .unwrap();
        assert!(saved.in_rotation, "{saved:?}");
        assert_eq!(app.log.len(), events + 1);
        let after = by_library(&home(&mut app), "full_body");
        assert!(after.in_rotation);

        let events = app.log.len();
        app.call()
            .save_template(SaveTemplateRequest {
                template: Some(after),
            })
            .unwrap();
        assert_eq!(app.log.len(), events);
    }

    /// A library template can go straight into the rotation; without
    /// saying so it is a reserve.
    #[test]
    fn a_library_template_can_be_added_into_the_rotation() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["full_body".into()],
                in_rotation: true,
            })
            .unwrap();
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["arms".into()],
                ..Default::default()
            })
            .unwrap();
        let after = home(&mut app);
        let full_body = by_library(&after, "full_body");
        assert!(full_body.in_rotation);
        assert!(!by_library(&after, "arms").in_rotation);
    }

    /// A copy renamed is the user's own: the entry can be added again
    /// beside it. One of the entry's name is the entry, never added twice.
    #[test]
    fn a_renamed_copy_is_the_users_own() {
        let mut app = App::new();
        let onboarded = onboard(&mut app, WeightUnit::Lb);
        let events = app.log.len();
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["stronglifts_b".into()],
                in_rotation: true,
            })
            .unwrap();
        assert_eq!(app.log.len(), events, "it has StrongLifts B");
        let mut edited = by_library(&onboarded, "stronglifts_b");
        edited.name = "Legs, mine".into();
        app.call()
            .save_template(SaveTemplateRequest {
                template: Some(edited),
            })
            .unwrap();
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["stronglifts_b".into()],
                in_rotation: true,
            })
            .unwrap();
        let after = app.view().home();
        assert_eq!(after.templates.len(), onboarded.templates.len() + 1);
        assert!(by_library(&after, "stronglifts_b").in_rotation);
    }

    /// Home's rotation check names what each reserve and each library
    /// entry the user does not have would add: the muscles its lifts train
    /// first that the rotation trains none of. One adding nothing, and an
    /// entry the user has, are not listed.
    #[test]
    fn the_check_names_what_each_workout_would_add() {
        let mut app = App::new();
        let onboarded = onboard(&mut app, WeightUnit::Lb);
        let adds = |home: &GetHomeResponse, template_id: &str, library_id: &str| {
            home.rotation_check
                .as_ref()
                .unwrap()
                .additions
                .iter()
                .find(|a| a.template_id == template_id && a.library_id == library_id)
                .map(|a| a.muscle_keys.clone())
        };
        let calves = "calves".to_string();
        let core = "core".to_string();
        // StrongLifts A and B train neither calves nor core.
        assert_eq!(
            adds(&onboarded, "", "lower"),
            Some(vec![calves.clone(), core.clone()])
        );
        assert_eq!(adds(&onboarded, "", "core"), Some(vec![core.clone()]));
        assert_eq!(adds(&onboarded, "", "big_three"), None, "adds nothing");

        // Core into the rotation, Legs as a reserve.
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["core".into()],
                in_rotation: true,
            })
            .unwrap();
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["legs".into()],
                ..Default::default()
            })
            .unwrap();
        let after = home(&mut app);
        let legs = by_library(&after, "legs").id;
        assert_eq!(adds(&after, "", "lower"), Some(vec![calves.clone()]));
        assert_eq!(adds(&after, &legs, ""), Some(vec![calves]));
        assert_eq!(adds(&after, "", "core"), None, "the user has it");
        assert_eq!(adds(&after, "", "legs"), None, "the user has it");
        assert!(after
            .rotation_check
            .unwrap()
            .additions
            .iter()
            .all(|a| a.template_id != by_library(&onboarded, "stronglifts_a").id));
    }

    /// The Manage sheet's drag: one reorder that also splits the list into
    /// the rotation and the reserves; without the split only the order
    /// changes. Library templates moved keep following the library.
    #[test]
    fn a_reorder_can_move_templates_between_rotation_and_reserves() {
        let mut app = App::new();
        let onboarded = onboard(&mut app, WeightUnit::Lb);
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["arms".into()],
                ..Default::default()
            })
            .unwrap();
        let a = by_library(&onboarded, "stronglifts_a").id;
        let b = by_library(&onboarded, "stronglifts_b").id;
        let arms = by_library(&home(&mut app), "arms").id;
        // Arms to the top of the rotation, B down to the reserves.
        app.call()
            .reorder_templates(ReorderTemplatesRequest {
                template_ids: vec![arms.clone(), a.clone(), b.clone()],
                rotation_count: Some(2),
            })
            .unwrap();
        let after = home(&mut app);
        let order: Vec<(&str, bool)> = after
            .templates
            .iter()
            .map(|t| (t.id.as_str(), t.in_rotation))
            .collect();
        assert_eq!(
            order,
            vec![
                (arms.as_str(), true),
                (a.as_str(), true),
                (b.as_str(), false)
            ]
        );

        // Order alone leaves the split as it is.
        app.call()
            .reorder_templates(ReorderTemplatesRequest {
                template_ids: vec![b.clone(), a.clone(), arms.clone()],
                ..Default::default()
            })
            .unwrap();
        let after = home(&mut app);
        let order: Vec<(&str, bool)> = after
            .templates
            .iter()
            .map(|t| (t.id.as_str(), t.in_rotation))
            .collect();
        assert_eq!(
            order,
            vec![
                (b.as_str(), false),
                (a.as_str(), true),
                (arms.as_str(), true)
            ]
        );

        let err = app
            .call()
            .reorder_templates(ReorderTemplatesRequest {
                template_ids: vec![a],
                rotation_count: Some(-1),
            })
            .unwrap_err();
        assert!(matches!(err, CoreError::InvalidArgument(_)));
    }

    /// A reserve is never suggested, however far behind its muscles are.
    #[test]
    fn the_suggestion_comes_from_the_rotation() {
        let mut app = App::new();
        let onboarded = onboard(&mut app, WeightUnit::Lb);
        app.call()
            .add_library_templates(AddLibraryTemplatesRequest {
                library_ids: vec!["arms".into()],
                ..Default::default()
            })
            .unwrap();
        let after = home(&mut app);
        let rotation: Vec<&str> = onboarded.templates.iter().map(|t| t.id.as_str()).collect();
        assert!(rotation.contains(&after.suggested_template_id.as_str()));
    }
}

/// Discarding a workout, under way or finished, leaves the account as if it
/// never happened: no workout under way, nothing in history, and the log
/// still replays to the same account.
#[test]
fn a_discarded_workout_is_gone() {
    let mut app = App::new();
    let kept = start(&mut app, &["squat"]);
    let end = finish(&mut app, &kept, |s| s.target_reps, NOW);
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: kept.id.clone(),
            ended_at_ms: end,
            rating: None,
        })
        .unwrap();
    let tested = start(&mut app, &["bench_press"]);
    app.call()
        .discard_workout(DiscardWorkoutRequest {
            workout_id: tested.id.clone(),
        })
        .unwrap();
    assert!(app.view().get_active_workout().workout.is_none());
    let finished = app.view().list_workout_summaries().workouts;
    assert_eq!(finished.len(), 1);
    assert_eq!(finished[0].workout.as_ref().unwrap().id, kept.id);

    app.call()
        .discard_workout(DiscardWorkoutRequest {
            workout_id: kept.id.clone(),
        })
        .unwrap();
    assert!(app.view().list_workout_summaries().workouts.is_empty());
    assert!(app
        .call()
        .discard_workout(DiscardWorkoutRequest {
            workout_id: kept.id.clone(),
        })
        .is_err());
}

/// One set of `started` done at `at`; returns it as recorded.
fn one_set(app: &mut App, started: &StartWorkoutResponse, at: i64) -> CompletedSet {
    let set = started.next_up_set.clone().unwrap();
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                workout_id: started.id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: set.target_reps,
                actual_weight: set.target_weight,
                completed_at_ms: at,
            }))],
        })
        .unwrap();
    // A full calibration rung waits for its answer before it rests and the ramp
    // goes on; answer Easy (a no-op for a non-rung set).
    let state = app
        .call()
        .append_workout_mutations(AppendWorkoutMutationsRequest {
            mutations: vec![mutation(Mutation::AnswerRung(AnswerRungRequest {
                workout_id: started.id.clone(),
                proposed_set_id: set.id.clone(),
                reps_left: RepsLeft::FivePlus as i32,
                jump_lb: 0.0,
            }))],
        })
        .unwrap()
        .workout_state
        .unwrap();
    state
        .completed_sets
        .into_iter()
        .find(|c| c.proposed_set_id == set.id)
        .unwrap()
}

fn end(app: &mut App, id: &str, at: i64) -> i64 {
    app.call()
        .end_workout(EndWorkoutRequest {
            workout_id: id.to_string(),
            ended_at_ms: at,
            rating: None,
        })
        .unwrap()
        .workout
        .unwrap()
        .ended_at_ms
}

/// Saved with how it went: the rating is the workout's, 0 to 4 (0 is a
/// rating, not "none"); unsaid, it has none; ending again changes nothing.
#[test]
fn a_saved_workout_keeps_its_rating() {
    let mut app = App::new();
    let rate = |app: &mut App, id: &str, rating: Option<i32>| {
        app.call()
            .end_workout(EndWorkoutRequest {
                workout_id: id.to_string(),
                ended_at_ms: 1_800_000_000_000,
                rating,
            })
            .unwrap()
            .workout
            .unwrap()
            .rating
    };
    let first = start(&mut app, &["squat"]);
    assert_eq!(rate(&mut app, &first.id, Some(9)), Some(4));
    assert_eq!(rate(&mut app, &first.id, Some(1)), Some(4), "ended once");
    let cooked = start(&mut app, &["squat"]);
    assert_eq!(rate(&mut app, &cooked.id, Some(0)), Some(0));
    let unsaid = start(&mut app, &["squat"]);
    assert_eq!(rate(&mut app, &unsaid.id, None), None);
}

/// A workout left running ends where the training did: its last set's end
/// plus that set's rest, at most five minutes. One ended sooner keeps its
/// time; one with nothing done ends when asked. The start always counts.
#[test]
fn a_workout_left_running_ends_after_its_last_set() {
    let mut app = App::new();
    let started = start(&mut app, &["squat"]);
    let done = one_set(&mut app, &started, NOW + 120_000);
    let rest = (done.rest_until_ms - done.ended_at_ms).min(300_000);
    assert!(rest > 0);
    let ended = end(&mut app, &started.id, NOW + 3 * 3_600_000);
    assert_eq!(ended, done.ended_at_ms + rest);
    let workout = app
        .view()
        .list_workout_summaries()
        .workouts
        .remove(0)
        .workout
        .unwrap();
    assert_eq!(
        workout.started_at_ms,
        started.workout.unwrap().started_at_ms
    );

    let mut app = App::new();
    let started = start(&mut app, &["squat"]);
    let done = one_set(&mut app, &started, NOW + 120_000);
    assert_eq!(
        end(&mut app, &started.id, done.ended_at_ms + 30_000),
        done.ended_at_ms + 30_000
    );

    let mut app = App::new();
    let started = start(&mut app, &["squat"]);
    assert_eq!(
        end(&mut app, &started.id, NOW + 3 * 3_600_000),
        NOW + 3 * 3_600_000
    );
}

/// Heart rate past the end is left out, and moving the end earlier takes
/// the readings after it with it. Only an ended workout's end moves.
#[test]
fn heart_rate_stays_within_the_workout() {
    let mut app = App::new();
    let started = start(&mut app, &["squat"]);
    let start_ms = started.workout.as_ref().unwrap().started_at_ms;
    assert!(app.call().move_workout_end(&started.id, NOW).is_err());
    let done = one_set(&mut app, &started, NOW + 120_000);
    let ended = end(&mut app, &started.id, NOW + 3 * 3_600_000);
    let at = |ms: i64| WorkoutHeartRatePoint {
        sampled_at_ms: ms,
        bpm: 120.0,
    };
    app.call()
        .record_heart_rate(
            &started.id,
            &[
                at(start_ms - 5_000),
                at(start_ms + 1_000),
                at(done.ended_at_ms),
                at(ended + 60_000),
            ],
        )
        .unwrap();
    let samples = |app: &mut App| {
        app.view()
            .get_workout_heart_rate(GetWorkoutHeartRateRequest {
                workout_id: started.id.clone(),
            })
            .unwrap()
            .samples
            .len()
    };
    assert_eq!(samples(&mut app), 2, "only those within the workout");
    app.call()
        .move_workout_end(&started.id, NOW + 60_000)
        .unwrap();
    assert_eq!(
        samples(&mut app),
        1,
        "the end moved, the later reading with it"
    );
}

/// One batch of changes, its response.
fn batch(app: &mut App, mutations: Vec<WorkoutMutation>) -> AppendWorkoutMutationsResponse {
    app.call()
        .append_workout_mutations(AppendWorkoutMutationsRequest { mutations })
        .unwrap()
}

fn complete_set(set: &ProposedSet, reps: i32, weight: f32, at: i64) -> WorkoutMutation {
    mutation(Mutation::CompleteSet(CompleteSetRequest {
        workout_id: set.workout_id.clone(),
        proposed_set_id: set.id.clone(),
        actual_reps: reps,
        actual_weight: weight,
        completed_at_ms: at,
    }))
}

mod refused_writes {
    use super::*;

    /// An empty mutation (or a kind this build doesn't know) is skipped
    /// like any other that can't apply: the rest of the batch still lands.
    #[test]
    fn an_empty_mutation_is_skipped() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["lateral_raise"]);
        let set = started.proposed_sets[0].clone();
        let state = batch(
            &mut app,
            vec![
                complete_set(&set, 10, 20.0, NOW + 100_000),
                WorkoutMutation { mutation: None },
            ],
        )
        .workout_state
        .unwrap();
        assert_eq!(state.completed_sets.len(), 1);
        assert_eq!(
            app.log.len(),
            5,
            "onboarding (with its rules, then the built-in ones), the start and the set"
        );
    }

    /// A done set with negative reps or a negative or non-finite weight
    /// fails the batch and records nothing. A weight past an edit's 2000
    /// is taken: the planner can propose one.
    #[test]
    fn a_done_set_out_of_range_is_refused() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "lateral_raise", 20.0, 10, &[10, 10], NOW - DAY);
        let started = start(&mut app, &["lateral_raise"]);
        let set = working(&started.proposed_sets, "lateral_raise")[0].clone();
        let logged = app.log.len();
        for (reps, weight) in [(10, f32::NAN), (10, f32::INFINITY), (10, -1.0), (-1, 20.0)] {
            let refused = app
                .call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![complete_set(&set, reps, weight, NOW + 100_000)],
                });
            assert!(refused.is_err(), "{reps} x {weight}");
        }
        assert_eq!(app.log.len(), logged, "nothing recorded");
        // The bounds themselves are fine, and so is a weight past 2000.
        for (n, weight) in [0.0, 3000.0].into_iter().enumerate() {
            let set = working(&started.proposed_sets, "lateral_raise")[n].clone();
            batch(&mut app, vec![complete_set(&set, 0, weight, NOW + 200_000)]);
        }
        assert_eq!(app.log.len(), logged + 2);
    }

    /// A rung whose append has been lifted is not undone: undone, it would
    /// keep that append, and done again append a second time.
    #[test]
    fn a_rung_whose_append_was_lifted_is_not_undone() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let rung1 = started.proposed_sets[0].clone();
        let state = batch(
            &mut app,
            vec![
                complete_set(&rung1, 5, rung1.target_weight, NOW + 100_000),
                mutation(Mutation::AnswerRung(AnswerRungRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: rung1.id.clone(),
                    reps_left: RepsLeft::FivePlus as i32,
                    jump_lb: 0.0,
                })),
            ],
        )
        .workout_state
        .unwrap();
        let rung2 = state.proposed_sets[1].clone();
        assert!(rung2.calibration);
        let state = batch(
            &mut app,
            vec![complete_set(&rung2, 3, rung2.target_weight, NOW + 300_000)],
        )
        .workout_state
        .unwrap();
        let done_id = |state: &GetWorkoutResponse, set: &ProposedSet| {
            state
                .completed_sets
                .iter()
                .find(|c| c.proposed_set_id == set.id)
                .unwrap()
                .id
                .clone()
        };
        let rung2_done = done_id(&state, &rung2);
        let undo = |id: &str| {
            mutation(Mutation::DeleteCompletedSet(DeleteCompletedSetRequest {
                workout_id: started.id.clone(),
                completed_set_id: id.to_string(),
            }))
        };

        // Before any of its append is lifted, the rung can be undone (and
        // takes the append back); done again, it appends once.
        let undone = batch(&mut app, vec![undo(&rung2_done)])
            .workout_state
            .unwrap();
        assert!(working(&undone.proposed_sets, "squat").is_empty());
        let state = batch(
            &mut app,
            vec![complete_set(&rung2, 3, rung2.target_weight, NOW + 400_000)],
        )
        .workout_state
        .unwrap();
        let rung2_done = done_id(&state, &rung2);
        let sets = working(&state.proposed_sets, "squat");
        assert!(!sets.is_empty());

        let lifted = batch(
            &mut app,
            vec![complete_set(
                &sets[0],
                5,
                sets[0].target_weight,
                NOW + 600_000,
            )],
        )
        .workout_state
        .unwrap();
        let logged = app.log.len();
        let rung1_done = done_id(&lifted, &rung1);
        for id in [&rung2_done, &rung1_done] {
            let refused = app
                .call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![undo(id)],
                });
            assert!(refused.is_err(), "the undo fails the call");
        }
        assert_eq!(app.log.len(), logged, "both refused");
        let after = app
            .view()
            .get_workout(GetWorkoutRequest {
                workout_id: started.id.clone(),
            })
            .unwrap();
        assert_eq!(after.proposed_sets, lifted.proposed_sets);
        assert_eq!(after.completed_sets, lifted.completed_sets);
    }

    /// A lift removed before any set and added again is planned around
    /// once, by its latest decision: its first log is not counted again.
    #[test]
    fn a_lift_added_back_is_planned_around_once() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        for exercise in ["squat", "barbell_row", "bench_press"] {
            import_session(&mut app, exercise, 95.0, 5, &[5, 5, 5], NOW - DAY);
        }
        let started = app
            .call()
            .start_workout(StartWorkoutRequest {
                exercises: vec!["squat".to_string(), "barbell_row".to_string()],
                ..Default::default()
            })
            .unwrap();
        let add = |exercise: &str| {
            mutation(Mutation::AddExercises(AddExercisesRequest {
                workout_id: started.id.clone(),
                exercises: vec![exercise.to_string()],
            }))
        };
        batch(
            &mut app,
            vec![
                mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
                    workout_id: started.id.clone(),
                    exercise: "squat".to_string(),
                })),
                add("squat"),
            ],
        );
        let record = app.account.workout(&started.id).unwrap();
        assert_eq!(record.exercise_logs.len(), 3, "squat has two logs");
        let planned: Vec<ExerciseDecision> = ["barbell_row", "squat"]
            .iter()
            .map(|ex| record.decision(ex).cloned().unwrap())
            .collect();
        let expected = schlift_core::plan::Planner::new(&app.account, app.now_ms)
            .workout(None, &["bench_press".to_string()], &planned)
            .pop()
            .unwrap();
        batch(&mut app, vec![add("bench_press")]);
        let bench = app
            .account
            .workout(&started.id)
            .unwrap()
            .decision("bench_press")
            .cloned()
            .unwrap();
        assert_eq!(bench, expected);
    }

    /// A non-finite number would be stored as `null` and never read again
    /// (on the phone, the server, or a partner's phone): an import or a
    /// plate colour holding one is refused and records nothing. Finite
    /// ones, even absurd, are taken.
    #[test]
    fn a_number_that_cant_be_stored_is_refused() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let logged = app.log.len();
        let before = app.account.clone();
        let import = |weight_lb| ImportHistory {
            starting_weights: vec![ExerciseWeight {
                exercise: "squat".to_string(),
                weight_lb,
            }],
            ..Default::default()
        };
        let plates = |weight| UpdateSettingRequest {
            setting: Some(UserSetting {
                setting: Some(user_setting::Setting::PlateColors(PlateColorsConfig {
                    plates: vec![PlateColor {
                        weight,
                        hex_color: "#fff".into(),
                    }],
                })),
            }),
        };
        for x in [f32::NAN, f32::INFINITY, f32::NEG_INFINITY] {
            let refused = app.call().import_history(import(x)).unwrap_err();
            assert!(matches!(refused, CoreError::InvalidArgument(_)), "{x}");
            let refused = app.call().update_setting(plates(x)).unwrap_err();
            assert!(matches!(refused, CoreError::InvalidArgument(_)), "{x}");
        }
        assert_eq!(app.log.len(), logged, "nothing recorded");
        assert_eq!(app.account, before, "nor applied");
        app.call().import_history(import(1e30)).unwrap();
        app.call().update_setting(plates(-5.0)).unwrap();
        assert_eq!(app.log.len(), logged + 2);
        for event in &app.log {
            let json = serde_json::to_string(event).unwrap();
            assert_eq!(&serde_json::from_str::<Event>(&json).unwrap(), event);
        }
    }
}

mod settings {
    use super::*;
    use schlift_core::weight_units::AppWeightUnit;

    fn snap_loadable_lb(weight_lb: f32, unit: AppWeightUnit) -> f32 {
        schlift_core::program::Program::builtin().snap_on_bar_lb(weight_lb, unit)
    }

    fn set(app: &mut App, setting: user_setting::Setting) {
        app.call()
            .update_setting(UpdateSettingRequest {
                setting: Some(UserSetting {
                    setting: Some(setting),
                }),
            })
            .unwrap();
    }

    fn unit(unit: WeightUnit) -> user_setting::Setting {
        user_setting::Setting::WeightUnit(WeightUnitConfig { unit: unit as i32 })
    }

    fn plates(n: usize) -> user_setting::Setting {
        user_setting::Setting::PlateColors(PlateColorsConfig {
            plates: vec![PlateColor::default(); n],
        })
    }

    /// One setting of each kind: a new one replaces only its own kind.
    #[test]
    fn a_setting_replaces_only_its_own_kind() {
        let mut app = App::new();
        set(&mut app, plates(1));
        set(&mut app, unit(WeightUnit::Kg));
        set(&mut app, plates(2));
        let settings = app.view().get_settings().settings;
        assert_eq!(settings.len(), 2);
        assert!(settings.contains(&UserSetting {
            setting: Some(plates(2))
        }));
        assert!(settings.contains(&UserSetting {
            setting: Some(unit(WeightUnit::Kg))
        }));
    }

    fn food(key: &str) -> user_setting::Setting {
        user_setting::Setting::FoodUnit(FoodUnitConfig { key: key.into() })
    }

    /// The food totals are counted in starts as burgers; a pick replaces
    /// the last pick and nothing else, and folds the same from the log and
    /// through a snapshot.
    #[test]
    fn a_food_is_kept_by_its_key_beside_the_other_settings() {
        let mut app = App::new();
        assert_eq!(app.account.food().key, "burger");
        set(&mut app, unit(WeightUnit::Kg));
        set(&mut app, food("pickle"));
        set(&mut app, food("octopus"));
        assert_eq!(app.account.food().key, "octopus");
        let settings = app.view().get_settings().settings;
        assert_eq!(settings.len(), 2, "{settings:?}");
        assert!(settings.contains(&UserSetting {
            setting: Some(food("octopus"))
        }));
        assert!(settings.contains(&UserSetting {
            setting: Some(unit(WeightUnit::Kg))
        }));

        let folded = Account::fold(&app.log);
        assert_eq!(folded.food().key, "octopus");
        assert_eq!(folded.settings, app.account.settings);
        let (restored, _) = schlift_core::snapshot::restore(&schlift_core::snapshot::snapshot(
            &app.account,
            app.log.len() as i64,
        ))
        .unwrap();
        assert_eq!(restored.food().key, "octopus");
    }

    /// Only a food the core has is recorded; one a newer app recorded (a
    /// food this version doesn't have) still folds, and counts in burgers.
    #[test]
    fn an_unknown_food_is_refused_but_folds_as_the_default() {
        let mut app = App::new();
        for key in ["", "space_icecream"] {
            let refused = app
                .call()
                .update_setting(UpdateSettingRequest {
                    setting: Some(UserSetting {
                        setting: Some(food(key)),
                    }),
                })
                .unwrap_err();
            assert!(matches!(refused, CoreError::InvalidArgument(_)), "{key}");
        }
        assert!(app.log.is_empty());

        let newer = r#"{"seq":1,"id":"e1","at_ms":1,"SettingUpdated":{"setting":{"setting":{"FoodUnit":{"key":"space_icecream"}}}}}"#;
        let event: Event = serde_json::from_str(newer).unwrap();
        let account = Account::fold([&event]);
        assert_eq!(account.settings.len(), 1, "kept as chosen");
        assert_eq!(account.food().key, "burger");
    }

    /// The foods, the default first, each with its kcal: what the app
    /// lists and divides by.
    #[test]
    fn every_food_is_listed() {
        let mut app = App::new();
        let listed = app.view().list_foods();
        assert_eq!(listed.current.unwrap().key, "burger", "until one is picked");
        set(&mut app, food("pickle"));
        assert_eq!(
            app.view().list_foods().current,
            Some(Food {
                key: "pickle".into(),
                kcal: 4
            })
        );
        let foods = listed.foods;
        assert_eq!(foods[0].key, "burger");
        assert_eq!(foods[0].kcal, 500);
        assert!(foods.len() >= 10);
        assert!(foods.iter().any(|f| f.key == "pickle" && f.kcal == 4));
    }

    /// A setting with nothing in it is refused and records nothing.
    #[test]
    fn an_empty_setting_is_refused() {
        let mut app = App::new();
        for setting in [None, Some(UserSetting { setting: None })] {
            let refused = app
                .call()
                .update_setting(UpdateSettingRequest { setting })
                .unwrap_err();
            assert!(matches!(refused, CoreError::InvalidArgument(_)));
        }
        assert!(app.log.is_empty());
        assert!(app.account.settings.is_empty());
    }

    /// A workout keeps rounding in the unit it started in when the unit
    /// changes while it runs; the next one starts in the new unit, and
    /// history imported after the change reads in it.
    #[test]
    fn a_unit_change_mid_workout_keeps_the_workouts_unit() {
        // A squat started in `started_in`, moved to 137 lb (its warmups
        // laid out again), with the unit changed first or not.
        let moved = |started_in: WeightUnit, change: Option<WeightUnit>| {
            let mut app = App::new();
            onboard(&mut app, started_in);
            import_session(&mut app, "squat", 135.0, 5, &[5, 5, 5], NOW - DAY);
            let started = start(&mut app, &["squat"]);
            if let Some(change) = change {
                set(&mut app, unit(change));
            }
            let state = batch(
                &mut app,
                vec![mutation(Mutation::AdjustExerciseWeight(
                    AdjustExerciseWeightRequest {
                        workout_id: started.id.clone(),
                        exercise: "squat".to_string(),
                        working_weight: 137.0,
                        target_reps: 0,
                        ..Default::default()
                    },
                ))],
            )
            .workout_state
            .unwrap();
            let weights: Vec<f32> = state
                .proposed_sets
                .iter()
                .map(|s| s.target_weight)
                .collect();
            (app, started, weights)
        };
        let (_, _, in_lb) = moved(WeightUnit::Lb, None);
        let (_, _, in_kg) = moved(WeightUnit::Kg, None);
        assert_ne!(in_lb, in_kg, "the warmups round differently in kg");
        let (mut app, started, changed) = moved(WeightUnit::Lb, Some(WeightUnit::Kg));
        assert_eq!(changed, in_lb, "still rounds in lb");
        app.call()
            .end_workout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: NOW + 200_000,
                rating: None,
            })
            .unwrap();

        app.now_ms = NOW + DAY;
        let next = start(&mut app, &["squat"]);
        assert_eq!(
            app.account.workout(&next.id).unwrap().unit,
            AppWeightUnit::Kg
        );
        for s in &next.proposed_sets {
            let kg = snap_loadable_lb(s.target_weight, AppWeightUnit::Kg);
            assert!((kg - s.target_weight).abs() < 1e-3, "{s:?}");
        }
        import_session(&mut app, "bench_press", 95.0, 5, &[5], NOW - 2 * DAY);
        let imported = app
            .account
            .workouts
            .iter()
            .find(|r| r.workout.ended_at_ms == NOW - 2 * DAY)
            .unwrap();
        assert_eq!(imported.unit, AppWeightUnit::Kg);
        assert_eq!(
            app.account.workout(&started.id).unwrap().unit,
            AppWeightUnit::Lb
        );
    }

    /// Each answer to the rung question lands in the workout's unit, not
    /// the one the settings changed to since.
    #[test]
    fn a_unit_change_mid_ramp_keeps_each_answer_in_the_workouts_unit() {
        // A fresh squat ramp started in lb, its first rung done, the unit
        // then set to `now_in`, then answered: the next squat set's weight.
        let next_after = |now_in: WeightUnit, reps_left: RepsLeft| {
            let mut app = App::new();
            onboard(&mut app, WeightUnit::Lb);
            let started = start(&mut app, &["squat"]);
            let rung = started.proposed_sets[0].clone();
            batch(
                &mut app,
                vec![complete_set(&rung, 5, rung.target_weight, NOW + 60_000)],
            );
            set(&mut app, unit(now_in));
            let state = batch(
                &mut app,
                vec![mutation(Mutation::AnswerRung(AnswerRungRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: rung.id.clone(),
                    reps_left: reps_left as i32,
                    jump_lb: 0.0,
                }))],
            )
            .workout_state
            .unwrap();
            state
                .proposed_sets
                .iter()
                .find(|s| {
                    s.exercise == "squat"
                        && !s.warmup
                        && !s.cancelled
                        && !state
                            .completed_sets
                            .iter()
                            .any(|c| c.proposed_set_id == s.id)
                })
                .map(|s| s.target_weight)
                .unwrap()
        };
        for reps_left in [RepsLeft::ZeroToOne, RepsLeft::FivePlus] {
            assert_eq!(
                next_after(WeightUnit::Kg, reps_left),
                next_after(WeightUnit::Lb, reps_left),
                "{reps_left:?}: still snapped in lb"
            );
        }
    }

    /// Onboarding again without a unit keeps the one set.
    #[test]
    fn onboarding_again_without_a_unit_keeps_it() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Kg);
        onboard(&mut app, WeightUnit::Unspecified);
        assert_eq!(app.account.unit(), AppWeightUnit::Kg);
    }
}

mod imports {
    use super::*;

    fn imported(id: &str, end: i64, exercise: &str, weight: f32) -> ImportedWorkout {
        let set_id = format!("{id}:0");
        ImportedWorkout {
            workout: Some(Workout {
                id: id.to_string(),
                name: "Imported".into(),
                started_at_ms: end - 3_600_000,
                ended_at_ms: end,
                ..Default::default()
            }),
            proposed_sets: vec![ProposedSet {
                id: set_id.clone(),
                workout_id: id.to_string(),
                exercise: exercise.to_string(),
                target_reps: 5,
                target_weight: weight,
                ..Default::default()
            }],
            completed_sets: vec![CompletedSet {
                id: format!("{set_id}:done"),
                workout_id: id.to_string(),
                proposed_set_id: set_id,
                actual_reps: 5,
                actual_weight: weight,
                ended_at_ms: end - 600_000,
                ..Default::default()
            }],
            ..Default::default()
        }
    }

    fn import(app: &mut App, workouts: Vec<ImportedWorkout>, starting: Vec<ExerciseWeight>) {
        app.call()
            .import_history(ImportHistory {
                workouts,
                starting_weights: starting,
            })
            .unwrap();
    }

    /// An import lands in time order among the workouts already held, once
    /// (a workout id already held is not imported again), with its heart
    /// rate and the starting weights it brings.
    #[test]
    fn an_import_is_folded_once_and_in_time_order() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let first = start(&mut app, &["lateral_raise"]);
        finish(&mut app, &first, |s| s.target_reps, NOW + 60_000);
        let running = start(&mut app, &["lateral_raise"]);

        let mut w1 = imported("W1", NOW - 10 * DAY, "squat", 135.0);
        w1.heart_rate = vec![WorkoutHeartRatePoint {
            sampled_at_ms: NOW - 10 * DAY - 1_800_000,
            bpm: 120.0,
        }];
        let w0 = imported("W0", NOW - 20 * DAY, "squat", 125.0);
        import(
            &mut app,
            vec![w1, w0, ImportedWorkout::default()],
            vec![ExerciseWeight {
                exercise: "squat".to_string(),
                weight_lb: 155.0,
            }],
        );
        let starts: Vec<i64> = app
            .account
            .workouts
            .iter()
            .map(|r| r.workout.started_at_ms)
            .collect();
        assert!(starts.windows(2).all(|w| w[0] <= w[1]), "{starts:?}");
        assert_eq!(
            app.account.workouts.len(),
            4,
            "an entry with no workout adds nothing"
        );
        assert_eq!(app.view().list_workout_summaries().workouts.len(), 3);
        assert_eq!(app.account.starting_weights[&("squat".to_string())], 155.0);
        assert_eq!(app.account.active_workout_id, running.id);
        let samples = app
            .view()
            .get_workout_heart_rate(GetWorkoutHeartRateRequest {
                workout_id: "W1".into(),
            })
            .unwrap()
            .samples;
        assert_eq!(samples.len(), 1);

        // Sent again, changed: the one held stays as it was.
        let before = app.account.workout("W1").unwrap().clone();
        import(
            &mut app,
            vec![imported("W1", NOW - 5 * DAY, "bench_press", 95.0)],
            vec![],
        );
        assert_eq!(app.account.workout("W1").unwrap(), &before);
        assert_eq!(app.account.workouts.len(), 4);
        assert_eq!(
            app.account.active_workout().map(|r| r.workout.id.clone()),
            Some(running.id.clone())
        );
    }
}

mod overrides {
    use super::*;

    fn set(app: &mut App, exercise: &str, weight: f32, reps: i32, sets: Option<i32>) -> bool {
        app.call()
            .set_override(SetOverrideRequest {
                exercise: exercise.to_string(),
                weight,
                reps,
                sets,
            })
            .map_err(|e| assert!(matches!(e, CoreError::InvalidArgument(_)), "{e:?}"))
            .is_ok()
    }

    /// The bounds an override must be within, which decide which stored
    /// overrides fold.
    #[test]
    fn override_limits() {
        let squat = "squat";
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        for (weight, reps, sets) in [
            (0.0, 5, None),
            (2000.0, 5, None),
            (100.0, 100, Some(1)),
            (100.0, 5, Some(20)),
        ] {
            assert!(
                set(&mut app, squat, weight, reps, sets),
                "{weight} {reps} {sets:?}"
            );
        }
        let held = app.account.overrides.clone();
        let logged = app.log.len();
        for (exercise, weight, reps, sets) in [
            (squat, 2000.5, 5, None),
            (squat, -1.0, 5, None),
            (squat, f32::NAN, 5, None),
            (squat, 100.0, 101, None),
            (squat, 100.0, 5, Some(0)),
            (squat, 100.0, 5, Some(21)),
            ("", 100.0, 5, None),
            ("not_a_lift", 100.0, 5, None),
        ] {
            assert!(
                !set(&mut app, exercise, weight, reps, sets),
                "{exercise} {weight} {reps} {sets:?}"
            );
            assert_eq!(app.account.overrides, held);
            assert_eq!(app.log.len(), logged);
        }
        // Reps of 0 or less remove it, whatever the weight.
        assert!(set(&mut app, squat, 99999.0, -1, None));
        assert!(!app.account.overrides.contains_key(squat));
    }
}

mod heart_rate_fold {
    use super::*;
    use schlift_core::events::HeartRateRecorded;

    fn event(id: &str, fact: Fact) -> Event {
        Event {
            seq: 0,
            id: id.to_string(),
            at_ms: NOW,
            fact,
        }
    }

    /// Heart rate folds as recorded: a second recording replaces the first,
    /// gaps that don't match the readings are refused, and a workout not
    /// held is not found.
    #[test]
    fn heart_rate_events_fold_as_recorded() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["lateral_raise"]);
        let start_ms = app
            .account
            .workout(&started.id)
            .unwrap()
            .workout
            .started_at_ms;
        let at = |ms: i64, bpm: f32| WorkoutHeartRatePoint {
            sampled_at_ms: start_ms + ms,
            bpm,
        };
        app.call()
            .record_heart_rate(&started.id, &[at(1_000, 100.0), at(2_000, 110.0)])
            .unwrap();
        app.call()
            .record_heart_rate(&started.id, &[at(3_000, 120.0)])
            .unwrap();
        assert_eq!(
            app.account.workout(&started.id).unwrap().heart_rate,
            vec![at(3_000, 120.0)],
            "the second replaces the first"
        );

        let mut bad = HeartRateRecorded::new(&started.id, &[at(1_000, 100.0)]);
        bad.packed = "not packed readings".to_string();
        let mut account = app.account.clone();
        assert!(matches!(
            account.apply(&event("bad", Fact::HeartRateRecorded(bad))),
            Err(CoreError::InvalidArgument(_))
        ));
        assert_eq!(account, app.account);

        let refused = app
            .call()
            .record_heart_rate("nope", &[at(1_000, 100.0)])
            .unwrap_err();
        assert!(matches!(refused, CoreError::NotFound(_)));
        let unknown = HeartRateRecorded::new("nope", &[at(1_000, 100.0)]);
        assert!(matches!(
            account.apply(&event("unknown", Fact::HeartRateRecorded(unknown))),
            Err(CoreError::NotFound(_))
        ));
    }
}

mod merges {
    use super::*;

    /// What a second device records, from the account as it last synced.
    fn on_device(
        log: &[Event],
        at: i64,
        write: impl FnOnce(&mut Call) -> Result<(), CoreError>,
    ) -> Vec<Event> {
        let mut account = Account::fold(log);
        let mut call = Call::new(&mut account, at, Uuid::new_v4().to_string());
        write(&mut call).unwrap();
        call.events
    }

    fn own_template(app: &mut App, name: &str) -> WorkoutTemplate {
        app.call()
            .save_template(SaveTemplateRequest {
                template: Some(WorkoutTemplate {
                    name: name.into(),
                    exercises: vec!["barbell_curl".to_string()],
                    ..Default::default()
                }),
            })
            .unwrap()
            .template
            .unwrap()
    }

    /// One device deletes a template while another, offline, edits it. A
    /// save placed after the delete brings the template back, at the end;
    /// a delete placed after the save removes it. Pinned as it is: a change
    /// to it is a change to every stored account.
    #[test]
    fn a_save_after_a_delete_keeps_the_template() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let arms = own_template(&mut app, "Arms");
        let synced = app.log.clone();
        let deleted = on_device(&synced, NOW + 10_000, |call| {
            call.delete_template(DeleteTemplateRequest {
                template_id: arms.id.clone(),
            })
            .map(|_| ())
        });
        let saved = on_device(&synced, NOW + 20_000, |call| {
            let mut edited = arms.clone();
            edited.name = "Big arms".into();
            call.save_template(SaveTemplateRequest {
                template: Some(edited),
            })
            .map(|_| ())
        });

        let delete_then_save: Vec<Event> = synced
            .iter()
            .chain(&deleted)
            .chain(&saved)
            .cloned()
            .collect();
        let account = Account::fold(&delete_then_save);
        let back = account.program.workout(&arms.id).expect("brought back");
        assert_eq!(back.name, "Big arms");
        assert_eq!(account.program.workouts.last(), Some(back));

        let save_then_delete: Vec<Event> = synced
            .iter()
            .chain(&saved)
            .chain(&deleted)
            .cloned()
            .collect();
        assert!(Account::fold(&save_then_delete)
            .program
            .workout(&arms.id)
            .is_none());
    }

    /// A reorder naming a template another device deleted skips that id;
    /// the others still take their place in the list (counted with the
    /// missing one) and the rotation count.
    #[test]
    fn a_reorder_naming_a_deleted_template_skips_it() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let gone = own_template(&mut app, "Gone");
        let ids: Vec<String> = app
            .account
            .program
            .workouts
            .iter()
            .map(|t| t.id.clone())
            .collect();
        let synced = app.log.clone();
        let deleted = on_device(&synced, NOW + 10_000, |call| {
            call.delete_template(DeleteTemplateRequest {
                template_id: gone.id.clone(),
            })
            .map(|_| ())
        });
        let mut order: Vec<String> = vec![gone.id.clone()];
        order.extend(ids.iter().rev().filter(|id| **id != gone.id).cloned());
        let reordered = on_device(&synced, NOW + 20_000, |call| {
            call.reorder_templates(ReorderTemplatesRequest {
                template_ids: order.clone(),
                rotation_count: Some(2),
            })
            .map(|_| ())
        });
        let log: Vec<Event> = synced
            .iter()
            .chain(&deleted)
            .chain(&reordered)
            .cloned()
            .collect();
        let account = Account::fold(&log);
        assert!(account.program.workout(&gone.id).is_none());
        assert_eq!(
            account
                .program
                .workouts
                .iter()
                .map(|t| t.id.clone())
                .collect::<Vec<_>>(),
            order[1..]
        );
        // The rotation counts the missing one: the first in it is the one
        // named second.
        for (position, w) in account.program.workouts.iter().enumerate() {
            assert_eq!(w.rotation, position < 1, "{}", w.id);
        }
    }
}

mod sessions {
    use super::*;

    fn set_session(workout_id: &str, session_id: &str) -> WorkoutMutation {
        mutation(Mutation::SetSession(SetWorkoutSessionRequest {
            workout_id: workout_id.into(),
            session_id: session_id.into(),
        }))
    }

    /// Who a workout was trained with is set on it, and goes to partners.
    #[test]
    fn a_session_is_set_on_the_workout() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["lateral_raise"]);
        batch(&mut app, vec![set_session(&started.id, "s1")]);
        let read = app
            .view()
            .get_workout(GetWorkoutRequest {
                workout_id: started.id.clone(),
            })
            .unwrap();
        assert_eq!(read.workout.unwrap().session_id, "s1");
        let recorded = &app.log.last().unwrap().fact;
        assert!(matches!(recorded, Fact::SessionSet(_)));
        assert!(schlift_core::session::shared_with_partners(recorded));

        let logged = app.log.len();
        batch(&mut app, vec![set_session("nope", "s2")]);
        assert_eq!(app.log.len(), logged, "no such workout: nothing logged");
    }

    fn note(workout_id: &str, note_id: &str, text: &str) -> WorkoutMutation {
        set_note(workout_id, "", note_id, text)
    }

    fn set_note(workout_id: &str, set_id: &str, note_id: &str, text: &str) -> WorkoutMutation {
        WorkoutMutation {
            mutation: Some(Mutation::WriteNote(WriteWorkoutNoteRequest {
                workout_id: workout_id.into(),
                note_id: note_id.into(),
                text: text.into(),
                set_id: set_id.into(),
                draft: false,
            })),
        }
    }

    fn draft(workout_id: &str, set_id: &str, note_id: &str, text: &str) -> WorkoutMutation {
        WorkoutMutation {
            mutation: Some(Mutation::WriteNote(WriteWorkoutNoteRequest {
                workout_id: workout_id.into(),
                note_id: note_id.into(),
                text: text.into(),
                set_id: set_id.into(),
                draft: true,
            })),
        }
    }

    /// A note left unsubmitted is a draft: kept, changed as a draft, and
    /// submitted by a change without the flag; never among a lift's notes
    /// until it is. A submitted note never goes back to a draft.
    #[test]
    fn a_draft_is_kept_until_submitted() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["lateral_raise"]);
        let set = started.proposed_sets[0].clone();
        let notes = |app: &App| {
            app.view()
                .get_workout(GetWorkoutRequest {
                    workout_id: started.id.clone(),
                })
                .unwrap()
                .workout
                .unwrap()
                .notes
        };
        let on_lift = |app: &App| {
            app.view()
                .list_exercise_notes(ListExerciseNotesRequest {
                    exercise: "lateral_raise".into(),
                })
                .unwrap()
                .notes
                .len()
        };
        batch(&mut app, vec![draft(&started.id, &set.id, "", "Shoulder")]);
        let written = notes(&app);
        assert!(written[0].draft);
        assert_eq!(on_lift(&app), 0, "a draft isn't among the lift's notes");
        let id = written[0].id.clone();
        batch(
            &mut app,
            vec![draft(&started.id, &set.id, &id, "Shoulder pinch")],
        );
        assert_eq!(
            (notes(&app)[0].text.as_str(), notes(&app)[0].draft),
            ("Shoulder pinch", true)
        );
        batch(
            &mut app,
            vec![set_note(&started.id, &set.id, &id, "Shoulder pinched")],
        );
        assert!(!notes(&app)[0].draft, "submitted");
        assert_eq!(on_lift(&app), 1);
        batch(
            &mut app,
            vec![draft(&started.id, &set.id, &id, "Shoulder fine")],
        );
        let kept = &notes(&app)[0];
        assert_eq!((kept.text.as_str(), kept.draft), ("Shoulder fine", false));
    }

    /// A note about a set names it; the next workout with that lift shows
    /// it (with the set) among its lift's past notes, and a set the
    /// workout hasn't is refused.
    #[test]
    fn a_set_note_shows_on_the_lift_next_time() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let first = start(&mut app, &["lateral_raise"]);
        let set = first.proposed_sets[0].clone();
        let logged = app.log.len();
        batch(&mut app, vec![set_note(&first.id, "nope", "", "x")]);
        assert_eq!(app.log.len(), logged, "no such set");
        batch(
            &mut app,
            vec![set_note(&first.id, &set.id, "", "Shoulder pinched")],
        );
        let from = app.now_ms;
        let ended = finish(&mut app, &first, |s| s.target_reps, from);
        app.now_ms = ended + DAY;
        let second = start(&mut app, &["lateral_raise", "squat"]);
        let read = app
            .view()
            .get_workout(GetWorkoutRequest {
                workout_id: second.id.clone(),
            })
            .unwrap();
        assert_eq!(read.past_notes.len(), 1);
        let past = &read.past_notes[0];
        assert_eq!(
            (
                past.exercise.as_str(),
                past.text.as_str(),
                past.workout_id.as_str()
            ),
            ("lateral_raise", "Shoulder pinched", first.id.as_str())
        );
        assert_eq!(
            (past.weight, past.reps),
            (set.target_weight, set.target_reps)
        );
        let first_read = app
            .view()
            .get_workout(GetWorkoutRequest {
                workout_id: first.id.clone(),
            })
            .unwrap();
        assert!(first_read.past_notes.is_empty(), "only earlier workouts'");
        assert_eq!(first_read.workout.unwrap().notes[0].set_id, set.id);

        // The lift's page of notes: every one, the workout under way's too,
        // newest first, and none about another lift.
        let raise = second.proposed_sets[0].clone();
        assert_eq!(raise.exercise, "lateral_raise");
        batch(
            &mut app,
            vec![set_note(&second.id, &raise.id, "", "Better today")],
        );
        let notes_on = |app: &App, lift: &str| {
            app.view()
                .list_exercise_notes(ListExerciseNotesRequest {
                    exercise: lift.into(),
                })
                .unwrap()
                .notes
                .into_iter()
                .map(|n| n.text)
                .collect::<Vec<_>>()
        };
        assert_eq!(
            notes_on(&app, "lateral_raise"),
            ["Better today", "Shoulder pinched"]
        );
        assert!(notes_on(&app, "squat").is_empty());
    }

    /// A note is written on the workout with its time, changed, removed;
    /// an empty or overlong one is refused; partners never get them.
    #[test]
    fn notes_are_written_changed_and_removed() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["lateral_raise"]);
        let notes = |app: &App| {
            app.view()
                .get_workout(GetWorkoutRequest {
                    workout_id: started.id.clone(),
                })
                .unwrap()
                .workout
                .unwrap()
                .notes
        };
        app.now_ms = NOW + 5_000;
        batch(&mut app, vec![note(&started.id, "", "  Left knee ok  ")]);
        let written = notes(&app);
        assert_eq!(written.len(), 1);
        assert_eq!(
            (written[0].text.as_str(), written[0].at_ms),
            ("Left knee ok", NOW + 5_000)
        );
        let recorded = &app.log.last().unwrap().fact;
        assert!(!schlift_core::session::shared_with_partners(recorded));

        let id = written[0].id.clone();
        app.now_ms = NOW + 9_000;
        batch(&mut app, vec![note(&started.id, &id, "Left knee sore")]);
        let changed = notes(&app);
        assert_eq!(changed[0].text, "Left knee sore");
        assert_eq!(
            changed[0].at_ms,
            NOW + 5_000,
            "a change keeps when it was written"
        );

        let logged = app.log.len();
        batch(
            &mut app,
            vec![
                note(&started.id, "", "   "),
                note(&started.id, "", &"x".repeat(2001)),
            ],
        );
        assert_eq!(app.log.len(), logged, "empty and overlong: nothing logged");

        batch(&mut app, vec![note(&started.id, &id, "")]);
        assert!(notes(&app).is_empty());
    }
}

mod programs {
    use super::*;
    use schlift_core::program::{ExerciseDef, Program, Progression, Reps, Settings};

    /// The account's program as a document to edit.
    fn current(app: &App) -> Program {
        (*app.account.program).clone()
    }

    fn set(app: &mut App, program: &Program, author: &str) -> SetProgramResponse {
        app.call()
            .set_program(SetProgramRequest {
                program_json: program.to_json(),
                note: "a test".into(),
                author: author.into(),
                ..Default::default()
            })
            .unwrap()
    }

    fn errors(problems: &[ProgramProblem]) -> Vec<String> {
        problems
            .iter()
            .filter(|p| p.error)
            .map(|p| format!("{}: {}", p.path, p.message))
            .collect()
    }

    fn zercher() -> ExerciseDef {
        ExerciseDef {
            key: "zercher_squat".into(),
            name: "Zercher Squat".into(),
            short_name: "Zercher".into(),
            equipment: schlift_core::program::EquipmentStyle::Barbell,
            one_dumbbell: false,
            weights: [("quads".to_string(), 1.0), ("glutes".to_string(), 0.5)].into(),
            // Heavy: warmups, a long rest, and linear.
            settings: Settings {
                rest_seconds: Some(180),
                warmups: Some(true),
                ..linear()
            },
            description: "The bar in the crooks of the elbows.".into(),
            form: String::new(),
            measure: Default::default(),
            per_side: false,
            tempo: String::new(),
            unsorted: false,
            also_called: Vec::new(),
        }
    }

    /// Three sets of five, a step a session.
    fn linear() -> Settings {
        Settings {
            sets: Some(3),
            reps: Some(Reps::One(5)),
            progression: Some(Progression::Linear {
                increment_lb: 0.0,
                deload_after_fails: 3,
                deload_factor: 0.9,
            }),
            ..Default::default()
        }
    }

    /// `p` with `lift` on [linear].
    fn with_linear(mut p: Program, lift: &str) -> Program {
        for e in p.exercises.iter_mut().filter(|e| e.key == lift) {
            e.settings = linear();
        }
        p
    }

    /// A program set whole is the one that plans, is in the history with
    /// who set it and why, and reads back through GetProgram.
    #[test]
    fn a_program_set_plans_and_is_kept() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let mut p = with_linear(current(&app), "squat");
        p.name = "Linear".into();
        let response = set(&mut app, &p, "mcp:test");
        assert_eq!(errors(&response.problems), Vec::<String>::new());
        let summary = response.summary.unwrap();
        assert_eq!(
            (summary.name.as_str(), summary.author.as_str()),
            ("Linear", "mcp:test")
        );
        assert_eq!(summary.note, "a test");

        let squat = plan(&app, "squat");
        assert_eq!(squat.progression_kind, "linear");
        assert_eq!(squat.sets, 3, "the lift's sets");

        let got = app.view().get_program();
        assert_eq!(Program::parse(&got.program_json).unwrap(), p);
        assert!(got.guide.contains("# Writing a Schlift program"));
        assert_eq!(home(&mut app).program.unwrap().name, "Linear");
        let version = app
            .view()
            .get_program_version(GetProgramVersionRequest { id: summary.id })
            .unwrap();
        assert_eq!(Program::parse(&version.program_json).unwrap(), p);
    }

    /// A draft with an error is refused and nothing is recorded: its
    /// problems come back, each with its path.
    #[test]
    fn a_bad_program_is_refused() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let events = app.log.len();
        let mut p = current(&app);
        p.defaults.sets = 0;
        let response = set(&mut app, &p, "mcp:test");
        assert!(response.summary.is_none());
        assert!(errors(&response.problems)
            .iter()
            .any(|e| e.starts_with("defaults.sets")));
        let not_json = app
            .call()
            .set_program(SetProgramRequest {
                program_json: "{".into(),
                ..Default::default()
            })
            .unwrap();
        assert!(!errors(&not_json.problems).is_empty());
        assert_eq!(app.log.len(), events, "nothing recorded");
        let checked = app
            .view()
            .validate_program(ValidateProgramRequest {
                program_json: p.to_json(),
            })
            .unwrap();
        assert_eq!(checked.problems, response.problems);
    }

    /// Two workouts of one name are refused as validating it says first,
    /// so a clean check means it sets.
    #[test]
    fn a_doubled_workout_name_is_said_before_it_is_set() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let mut p = current(&app);
        let other = p.workouts[1].name.clone();
        p.workouts[0].name = other;
        let checked = app
            .view()
            .validate_program(ValidateProgramRequest {
                program_json: p.to_json(),
            })
            .unwrap();
        assert!(
            !errors(&checked.problems).is_empty(),
            "{:?}",
            checked.problems
        );
        let response = set(&mut app, &p, "mcp:test");
        assert!(response.summary.is_none());
        assert_eq!(checked.problems, response.problems);
    }

    /// A program the account has history against can't drop the lifts in
    /// it.
    #[test]
    fn a_program_keeps_the_lifts_the_account_has_done() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
        let mut p = current(&app);
        p.exercises.retain(|e| e.key != "squat");
        for w in &mut p.workouts {
            w.exercises.retain(|e| e != "squat");
        }
        let response = set(&mut app, &p, "mcp:test");
        assert!(errors(&response.problems)
            .iter()
            .any(|e| e.contains("\"squat\" has history")));
    }

    /// An exercise the program adds is planned, ramped, laid out, lifted
    /// and progressed like any other, and the app can list it.
    #[test]
    fn a_custom_exercise_trains_end_to_end() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let mut p = current(&app);
        p.exercises.push(zercher());
        p.workouts.push(schlift_core::program::WorkoutDef {
            id: "z".into(),
            name: "Zercher day".into(),
            exercises: vec!["zercher_squat".into(), "pull_up".into()],
            rotation: true,
            notes: String::new(),
            groups: Vec::new(),
            lifts: Default::default(),
        });
        assert_eq!(
            errors(&set(&mut app, &p, "mcp:test").problems),
            Vec::<String>::new()
        );
        let listed = app.view().list_exercises();
        let info = listed
            .exercises
            .iter()
            .find(|e| e.key == "zercher_squat")
            .expect("listed");
        assert_eq!(info.name, "Zercher Squat");
        assert_eq!(listed.lb.unwrap().bar, 45.0);

        // Never done: it ramps.
        let first = app
            .call()
            .start_workout(StartWorkoutRequest {
                template_id: "z".into(),
                ..Default::default()
            })
            .unwrap();
        let d = decision(&first, "zercher_squat");
        assert!(d.calibration);
        assert_eq!((d.rep_low, d.rep_high), (5, 5));
        app.call()
            .discard_workout(DiscardWorkoutRequest {
                workout_id: first.id,
            })
            .unwrap();

        // With a session behind it: linear, five more pounds.
        import_session(&mut app, "zercher_squat", 135.0, 5, &[5, 5, 5], NOW - DAY);
        let next = plan(&app, "zercher_squat");
        assert_eq!((next.weight, next.reps, next.sets), (140.0, 5, 3));
        let started = app
            .call()
            .start_workout(StartWorkoutRequest {
                template_id: "z".into(),
                ..Default::default()
            })
            .unwrap();
        assert_eq!(working(&started.proposed_sets, "zercher_squat").len(), 3);
        assert!(
            started
                .proposed_sets
                .iter()
                .any(|s| s.exercise == "zercher_squat" && s.warmup),
            "heavy: a warmup ladder"
        );
    }

    /// An app edit made offline lands on a program set meanwhile instead
    /// of undoing it.
    #[test]
    fn an_edit_rebases_onto_a_program_set_meanwhile() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let synced = app.log.clone();
        let workout = app.account.program.workouts[0].clone();
        // The phone, offline: renames a workout.
        let mut phone = Account::fold(&synced);
        let mut call = Call::new(&mut phone, NOW + 10_000, "phone");
        let mut renamed = schlift_core::api::template_of(&workout);
        renamed.name = "Mine".into();
        call.save_template(SaveTemplateRequest {
            template: Some(renamed),
        })
        .unwrap();
        let edit = call.events.clone();
        // The assistant, meanwhile: a new rule for squat.
        let mut p = with_linear(current(&app), "squat");
        p.name = "Assistant".into();
        let mut server = Account::fold(&synced);
        let mut call = Call::new(&mut server, NOW + 5_000, "assistant");
        call.set_program(SetProgramRequest {
            program_json: p.to_json(),
            author: "mcp:test".into(),
            ..Default::default()
        })
        .unwrap();
        let program = call.events.clone();
        // Placed: the assistant's program, then the phone's edit.
        let log: Vec<Event> = synced
            .iter()
            .chain(&program)
            .chain(&edit)
            .cloned()
            .collect();
        let account = Account::fold(&log);
        assert_eq!(account.program.name, "Assistant", "kept");
        assert_eq!(
            account.program.exercise("squat").unwrap().settings,
            linear()
        );
        assert_eq!(account.program.workout(&workout.id).unwrap().name, "Mine");
    }

    /// A workout keeps the rules it was planned under: a program set while
    /// it runs changes none of its sets, here or on a partner's phone.
    #[test]
    fn a_workout_keeps_its_rules() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
        let mut p = current(&app);
        p.warmups.ladder.truncate(2);
        p.warmups.rest_seconds = 45;
        set(&mut app, &p, "mcp:test");
        let started = start(&mut app, &["squat"]);
        let warmups = |sets: &[ProposedSet]| {
            sets.iter()
                .filter(|s| s.warmup)
                .map(|s| (s.target_weight, s.rest_seconds))
                .collect::<Vec<_>>()
        };
        let before = warmups(&started.proposed_sets);
        assert_eq!(before.len(), 2);
        assert_eq!(before[0].1, 45);
        // Back to the built-in rules mid-workout.
        app.call()
            .reset_program(ResetProgramRequest::default())
            .unwrap();
        let after = app
            .view()
            .get_workout(GetWorkoutRequest {
                workout_id: started.id.clone(),
            })
            .unwrap();
        assert_eq!(warmups(&after.proposed_sets), before);
        // A partner folds the same sets from the workout's events alone.
        let shared: Vec<Event> = app
            .log
            .iter()
            .filter(|e| schlift_core::session::shared_with_partners(&e.fact))
            .filter(|e| e.workout_id() == Some(started.id.as_str()))
            .cloned()
            .collect();
        let seen = schlift_core::session::partner_status(&shared, NOW - 60_000, 0, NOW).unwrap();
        assert_eq!(seen.proposed_sets, after.proposed_sets);
    }

    /// Back to the built-in rules: the workouts stay, and so does a lift
    /// of the program's own that they or the history name.
    #[test]
    fn a_reset_keeps_the_workouts_and_custom_lifts() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let mut p = current(&app);
        p.exercises.push(zercher());
        set(&mut app, &p, "mcp:test");
        import_session(&mut app, "zercher_squat", 135.0, 5, &[5, 5, 5], NOW - DAY);
        let workouts = app.account.program.workouts.clone();
        assert!(!app.view().program_summary().builtin_rules);
        let summary = app
            .call()
            .reset_program(ResetProgramRequest::default())
            .unwrap()
            .summary
            .unwrap();
        assert_eq!(summary.author, "app");
        assert!(summary.builtin_rules, "nothing left to reset");
        let program = &app.account.program;
        assert_eq!(program.workouts, workouts);
        let kept = program.exercise("zercher_squat").expect("kept");
        assert!(kept.settings.is_empty(), "by the built-in rules again");
        assert_eq!(
            plan(&app, "zercher_squat").progression_kind,
            "estimated_max"
        );
    }

    /// With no workout saved, a forward run repeats the last workout's
    /// lifts; or does the lifts asked for.
    #[test]
    fn a_forward_run_needs_no_saved_workout() {
        // History imported, never onboarded: no workouts in the program.
        let mut app = App::new();
        import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        let p = with_linear(current(&app), "squat");
        let run = |exercises: Vec<String>| {
            app.view()
                .simulate_program(SimulateProgramRequest {
                    program_json: p.to_json(),
                    sessions: 3,
                    exercises,
                    ..Default::default()
                })
                .unwrap()
        };
        let last = run(Vec::new());
        assert_eq!(last.workouts.len(), 3);
        assert!(last
            .workouts
            .iter()
            .all(|w| !w.past && w.lifts.iter().map(|l| l.exercise.as_str()).eq(["squat"])));
        let asked = run(vec!["bench_press".into(), "squat".into()]);
        assert!(asked.workouts.iter().all(|w| w
            .lifts
            .iter()
            .map(|l| l.exercise.as_str())
            .eq(["bench_press", "squat"])));
    }

    /// Back to an earlier program: its rules, today's workouts.
    #[test]
    fn going_back_to_an_earlier_program_keeps_todays_workouts() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let mut earlier_program = with_linear(current(&app), "squat");
        earlier_program.name = "Linear".into();
        set(&mut app, &earlier_program, "mcp:test");
        let earlier = app.view().program_summary().id;
        let mut later = current(&app);
        later
            .exercises
            .iter_mut()
            .for_each(|e| e.settings = Default::default());
        later.warmups.rest_seconds = 45;
        set(&mut app, &later, "mcp:test");
        let workouts = app.account.program.workouts.clone();
        let summary = app
            .call()
            .reset_program(ResetProgramRequest {
                to: earlier.clone(),
            })
            .unwrap()
            .summary
            .unwrap();
        assert_eq!(summary.author, "app");
        assert_eq!(summary.note, "Back to Linear");
        assert!(!summary.builtin_rules);
        let program = &app.account.program;
        assert_eq!(program.workouts, workouts);
        assert_eq!(program.exercise("squat").unwrap().settings, linear());
        assert_ne!(program.warmups.rest_seconds, 45);
        assert!(matches!(
            app.call()
                .reset_program(ResetProgramRequest { to: "nope".into() }),
            Err(CoreError::NotFound(_))
        ));
    }

    /// The simulator: forward under linear, a step a session while every
    /// rep is hit; held when the last set falls short; and the history
    /// planned again by a draft beside what was recorded.
    #[test]
    fn a_draft_can_be_simulated() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 3 * DAY);
        import_session(&mut app, "squat", 205.0, 5, &[5, 5, 4], NOW - DAY);
        let p = with_linear(current(&app), "squat");
        let squats = |effort: SimulatedEffort, sessions: i32| {
            app.view()
                .simulate_program(SimulateProgramRequest {
                    program_json: p.to_json(),
                    sessions,
                    every_days: 2,
                    effort: effort as i32,
                    template_id: app.account.program.workouts[0].id.clone(),
                    history: 2,
                    ..Default::default()
                })
                .unwrap()
        };
        let run = squats(SimulatedEffort::AllHit, 3);
        assert!(run.problems.iter().all(|p| !p.error));
        let (past, ahead): (Vec<_>, Vec<_>) = run.workouts.iter().partition(|w| w.past);
        assert_eq!(past.len(), 2);
        let recorded_then = |w: &SimulatedWorkout| {
            w.lifts
                .iter()
                .find(|l| l.exercise == "squat")
                .map(|l| (l.decision.as_ref().unwrap().weight, l.done_weight, l.hit))
        };
        // The second past session: the draft would have said 205 after 200
        // × 5 × 3; 205 was lifted, a rep short.
        assert_eq!(recorded_then(past[1]), Some((205.0, 205.0, false)));
        let weights: Vec<f32> = ahead.iter().map(|w| recorded_then(w).unwrap().0).collect();
        assert_eq!(
            weights,
            vec![205.0, 210.0, 215.0],
            "a miss holds, then a step a session"
        );
        let held = squats(SimulatedEffort::LastSetShort, 3);
        let weights: Vec<f32> = held
            .workouts
            .iter()
            .filter(|w| !w.past)
            .map(|w| recorded_then(w).unwrap().0)
            .collect();
        assert_eq!(
            weights,
            vec![205.0, 205.0, 180.0],
            "three misses: 90%, snapped down"
        );
        // Nothing of either is recorded.
        assert_eq!(Account::fold(&app.log), app.account);
    }
}

/// Every set type end to end (docs/plans/set-types.md): a program's scheme
/// lays out the sets, a workout's groups alternate them, and what's done
/// feeds back as each kind should.
mod set_types {
    use super::*;
    use schlift_core::program::{GroupDef, Measure, Program, WorkoutDef};

    fn current(app: &App) -> Program {
        (*app.account.program).clone()
    }

    fn set_program(app: &mut App, program: &Program) {
        let set = app
            .call()
            .set_program(SetProgramRequest {
                program_json: program.to_json(),
                note: "set types".into(),
                author: "test".into(),
                ..Default::default()
            })
            .unwrap();
        let errors: Vec<_> = set.problems.iter().filter(|p| p.error).collect();
        assert!(errors.is_empty(), "{errors:?}");
    }

    /// An onboarded account whose `lifts` each have a finished session, so
    /// they're planned from a max rather than ramped.
    fn trained(lifts: &[(&str, f32)]) -> App {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        for (lift, weight) in lifts {
            import_session(&mut app, lift, *weight, 5, &[5, 5, 5], NOW - 2 * DAY);
        }
        app
    }

    fn scheme_on(app: &mut App, lift: &str, scheme: &str) {
        let mut p = current(app);
        for e in p.exercises.iter_mut().filter(|e| e.key == lift) {
            e.settings.scheme = Some(scheme.into());
        }
        set_program(app, &p);
    }

    fn role(s: &ProposedSet) -> SetRole {
        SetRole::try_from(s.role).unwrap()
    }

    #[test]
    fn a_top_set_then_back_offs_at_their_share() {
        let mut app = trained(&[("squat", 200.0)]);
        scheme_on(&mut app, "squat", "top_backoff");
        let started = start(&mut app, &["squat"]);
        let sets = working(&started.proposed_sets, "squat");
        let d = decision(&started, "squat");
        assert_eq!(d.scheme, "top_backoff");
        assert_eq!(d.sets as usize, sets.len(), "every set is a main set");
        assert_eq!(role(&sets[0]), SetRole::Top);
        let top = sets[0].target_weight;
        assert_eq!(top, d.weight);
        for back in &sets[1..] {
            assert_eq!(role(back), SetRole::Backoff);
            assert_eq!(back.target_reps, 8);
            assert!((back.fraction - 0.85).abs() < 1e-6);
            assert!(
                back.target_weight < top && back.target_weight % 5.0 == 0.0,
                "{back:?}"
            );
        }
    }

    /// Squat on a scheme whose working sets say what a miss does.
    fn on_miss(on_miss: serde_json::Value) -> App {
        let mut app = trained(&[("squat", 200.0)]);
        let mut doc = serde_json::to_value(current(&app)).unwrap();
        doc["schemes"]["careful"] = serde_json::json!({ "steps": [
            { "role": "working", "count": "rest", "on_miss": on_miss }
        ]});
        set_program(&mut app, &Program::parse(&doc.to_string()).unwrap());
        scheme_on(&mut app, "squat", "careful");
        app
    }

    fn edit(set: &CompletedSet, reps: i32) -> WorkoutMutation {
        mutation(Mutation::EditCompletedSet(EditCompletedSetRequest {
            workout_id: set.workout_id.clone(),
            completed_set_id: set.id.clone(),
            actual_reps: reps,
            actual_weight: set.actual_weight,
        }))
    }

    /// A miss on a set that says so rests longer and lightens the sets
    /// still to do; put back to every rep, they're as they were.
    #[test]
    fn a_miss_rests_longer_and_lightens_what_is_left_until_it_is_put_back() {
        let mut app = on_miss(serde_json::json!({ "rest_seconds": 240, "fraction": 0.9 }));
        let started = start(&mut app, &["squat"]);
        let sets = working(&started.proposed_sets, "squat");
        assert!(sets.len() >= 3);
        let planned = sets[1].target_weight;
        let at = NOW + 60_000;
        let state = batch(
            &mut app,
            vec![complete_set(&sets[0], 3, sets[0].target_weight, at)],
        )
        .workout_state
        .unwrap();
        let done = state.completed_sets[0].clone();
        assert_eq!(done.rest_until_ms, at + 240_000, "the miss's rest");
        let later = working(&state.proposed_sets, "squat");
        assert!(later[1].target_weight < planned, "lighter: {later:?}");
        assert!(later[1].target_weight >= planned * 0.85);
        assert!(later[1..].iter().all(|s| s.miss_from == sets[0].id));

        let state = batch(&mut app, vec![edit(&done, sets[0].target_reps)])
            .workout_state
            .unwrap();
        let back = working(&state.proposed_sets, "squat");
        assert_eq!(back[1].target_weight, planned, "put back: as planned");
        assert!(back.iter().all(|s| s.miss_from.is_empty()));
        assert_ne!(state.completed_sets[0].rest_until_ms, at + 240_000);
    }

    /// Marked a miss a minute after it was done, the rest still runs from
    /// when the set ended: a minute of the miss's rest is already gone.
    #[test]
    fn a_miss_marked_later_rests_from_the_end_of_the_set() {
        let mut app = on_miss(serde_json::json!({ "rest_seconds": 300 }));
        let started = start(&mut app, &["squat"]);
        let sets = working(&started.proposed_sets, "squat");
        let ended = app.now_ms + 60_000;
        let state = batch(
            &mut app,
            vec![complete_set(
                &sets[0],
                sets[0].target_reps,
                sets[0].target_weight,
                ended,
            )],
        )
        .workout_state
        .unwrap();
        let done = state.completed_sets[0].clone();
        app.now_ms = ended + 60_000;
        let state = batch(&mut app, vec![edit(&done, sets[0].target_reps - 1)])
            .workout_state
            .unwrap();
        assert_eq!(state.completed_sets[0].rest_until_ms, ended + 300_000);
        let snap = state.state_snapshot.unwrap();
        assert_eq!(snap.rest_until_ms, ended + 300_000, "4:00 left, not 5:00");
    }

    /// A miss rest under the set's usual one never shortens it.
    #[test]
    fn a_miss_rest_never_shortens_the_usual_rest() {
        let mut app = on_miss(serde_json::json!({ "rest_seconds": 30 }));
        let started = start(&mut app, &["squat"]);
        let sets = working(&started.proposed_sets, "squat");
        let at = NOW + 60_000;
        let state = batch(
            &mut app,
            vec![complete_set(&sets[0], 3, sets[0].target_weight, at)],
        )
        .workout_state
        .unwrap();
        assert_eq!(
            state.completed_sets[0].rest_until_ms,
            at + sets[0].rest_seconds as i64 * 1000,
            "the usual rest, not 30 s"
        );
    }

    /// Stop drops the lift's sets still to do; the miss undone brings them
    /// back.
    #[test]
    fn a_miss_that_stops_drops_the_rest_until_undone() {
        let mut app = on_miss(serde_json::json!({ "stop": true }));
        let started = start(&mut app, &["squat"]);
        let sets = working(&started.proposed_sets, "squat");
        let state = batch(
            &mut app,
            vec![complete_set(
                &sets[0],
                2,
                sets[0].target_weight,
                NOW + 60_000,
            )],
        )
        .workout_state
        .unwrap();
        assert_eq!(
            working(&state.proposed_sets, "squat").len(),
            1,
            "the rest dropped"
        );
        let done = state.completed_sets[0].clone();
        let state = batch(
            &mut app,
            vec![mutation(Mutation::DeleteCompletedSet(
                DeleteCompletedSetRequest {
                    workout_id: done.workout_id.clone(),
                    completed_set_id: done.id.clone(),
                },
            ))],
        )
        .workout_state
        .unwrap();
        assert_eq!(working(&state.proposed_sets, "squat").len(), sets.len());
    }

    #[test]
    fn an_on_miss_must_say_one_thing_that_fits() {
        let app = trained(&[("squat", 200.0)]);
        for bad in [
            serde_json::json!({}),
            serde_json::json!({ "stop": true, "fraction": 0.9 }),
            serde_json::json!({ "fraction": 1.2 }),
        ] {
            let mut doc = serde_json::to_value(current(&app)).unwrap();
            doc["schemes"]["careful"] = serde_json::json!({ "steps": [
                { "role": "working", "count": "rest", "on_miss": bad }
            ]});
            let (_, problems) = schlift_core::program::validate(&doc.to_string());
            assert!(
                problems
                    .iter()
                    .any(|p| p.error && p.path.contains("on_miss")),
                "{bad}: {problems:?}"
            );
        }
    }

    /// Drops chain off the set before them with no rest between; minis
    /// follow a short pause; after the last, the lift's usual rest.
    #[test]
    fn drops_chain_and_minis_pause() {
        let mut app = trained(&[("bench_press", 150.0), ("lateral_raise", 20.0)]);
        scheme_on(&mut app, "bench_press", "drop_finish");
        scheme_on(&mut app, "lateral_raise", "myo");
        let started = start(&mut app, &["bench_press", "lateral_raise"]);
        let bench = working(&started.proposed_sets, "bench_press");
        let drops: Vec<_> = bench.iter().filter(|s| role(s) == SetRole::Drop).collect();
        assert_eq!(drops.len(), 2);
        let last_main = bench
            .iter()
            .rev()
            .find(|s| role(s) == SetRole::Unspecified)
            .unwrap();
        assert_eq!(last_main.rest_seconds, 0, "straight into the drop");
        assert!((drops[0].fraction - 0.8).abs() < 1e-6 && (drops[1].fraction - 0.64).abs() < 1e-6);
        assert!(drops[0].target_weight < last_main.target_weight);
        assert!(drops[1].target_weight < drops[0].target_weight);
        let class_rest = decision(&started, "bench_press").rest_seconds;
        assert_eq!(drops[1].rest_seconds, class_rest);

        let raise = working(&started.proposed_sets, "lateral_raise");
        assert_eq!(role(&raise[0]), SetRole::Unspecified);
        assert_eq!(
            raise[0].rest_seconds, 15,
            "a short pause before the first mini"
        );
        let minis: Vec<_> = raise.iter().filter(|s| role(s) == SetRole::Mini).collect();
        assert_eq!(minis.len(), 4);
        assert!(minis.iter().all(|m| m.target_reps == 4));
    }

    /// A superset alternates its two lifts round by round, rests the short
    /// transition between them and its own rest after a round, and isn't
    /// over until both are.
    #[test]
    fn a_superset_alternates() {
        let mut app = trained(&[("bench_press", 150.0), ("barbell_row", 135.0)]);
        let mut p = current(&app);
        p.workouts.push(WorkoutDef {
            id: "ss".into(),
            name: "Superset".into(),
            exercises: vec!["bench_press".into(), "barbell_row".into()],
            rotation: true,
            notes: String::new(),
            groups: vec![GroupDef {
                exercises: vec!["bench_press".into(), "barbell_row".into()],
                rest_seconds: Some(90),
            }],
            lifts: Default::default(),
        });
        set_program(&mut app, &p);
        let started = app
            .call()
            .start_workout(StartWorkoutRequest {
                template_id: "ss".into(),
                ..Default::default()
            })
            .unwrap();
        let order: Vec<&ProposedSet> = started
            .proposed_sets
            .iter()
            .filter(|s| !s.warmup && !s.calibration)
            .collect();
        let lifts: Vec<&str> = order.iter().map(|s| s.exercise.as_str()).collect();
        assert!(lifts.len() >= 4, "{lifts:?}");
        for (i, lift) in lifts.iter().enumerate() {
            assert_eq!(
                *lift,
                if i % 2 == 0 {
                    "bench_press"
                } else {
                    "barbell_row"
                },
                "{lifts:?}"
            );
        }
        assert!(order.iter().all(|s| s.group == "g1"));
        assert!(order
            .iter()
            .filter(|s| s.exercise == "bench_press")
            .all(|s| s.rest_seconds == 15));
        assert!(order
            .iter()
            .filter(|s| s.exercise == "barbell_row")
            .all(|s| s.rest_seconds == 90));
        // Warmups lead, ahead of the first round.
        let first_working = started
            .proposed_sets
            .iter()
            .position(|s| !s.warmup)
            .unwrap();
        assert!(started.proposed_sets[..first_working]
            .iter()
            .all(|s| s.warmup));

        // Bench's last set with a row still to go rests the transition, not
        // the end-of-lift rest.
        let mut t = NOW;
        let n = order.len();
        let mut done = Vec::new();
        for set in &order[..n - 2] {
            done.push(complete_set(set, set.target_reps, set.target_weight, t));
            t += 60_000;
        }
        let bench_last = order[n - 2];
        done.push(complete_set(
            bench_last,
            bench_last.target_reps,
            bench_last.target_weight,
            t,
        ));
        batch(&mut app, done);
        let record = app.account.workout(&started.id).unwrap();
        let last = record
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == bench_last.id)
            .unwrap();
        assert_eq!(last.rest_until_ms, t + 15_000);
    }

    /// EMOM: each set starts its interval after the last one started.
    #[test]
    fn emom_rests_until_the_next_start() {
        let mut app = trained(&[("squat", 200.0)]);
        scheme_on(&mut app, "squat", "emom");
        let started = start(&mut app, &["squat"]);
        let sets = working(&started.proposed_sets, "squat");
        assert!(sets.iter().all(|s| s.every_seconds == 60));
        batch(
            &mut app,
            vec![mutation(Mutation::StartSet(StartSetRequest {
                workout_id: started.id.clone(),
                proposed_set_id: sets[0].id.clone(),
                started_at_ms: NOW,
            }))],
        );
        batch(
            &mut app,
            vec![complete_set(
                &sets[0],
                sets[0].target_reps,
                sets[0].target_weight,
                NOW + 20_000,
            )],
        );
        let record = app.account.workout(&started.id).unwrap();
        assert_eq!(record.completed_sets[0].rest_until_ms, NOW + 60_000);
    }

    /// A lift with effort targets asks once, after its last set with one;
    /// the answer is kept; a set without one never asks.
    #[test]
    fn an_effort_target_asks_once() {
        let mut app = trained(&[("squat", 200.0)]);
        let mut p = current(&app);
        p.schemes.get_mut("top_backoff").unwrap().steps[1].rir = Some(2);
        for e in p.exercises.iter_mut().filter(|e| e.key == "squat") {
            e.settings.scheme = Some("top_backoff".into());
        }
        set_program(&mut app, &p);
        let started = start(&mut app, &["squat"]);
        let sets = working(&started.proposed_sets, "squat");
        assert_eq!(sets[0].target_rir, None);
        assert_eq!(sets[1].target_rir, Some(2));
        let response = batch(
            &mut app,
            vec![complete_set(&sets[0], 5, sets[0].target_weight, NOW)],
        );
        let open = response
            .workout_state
            .as_ref()
            .map(|w| w.effort_question_set_id.clone());
        assert_eq!(open.as_deref(), Some(""), "the top set has no target");
        // Back-offs before the last don't ask.
        let mut t = NOW + 200_000;
        for set in &sets[1..sets.len() - 1] {
            let response = batch(&mut app, vec![complete_set(set, 8, set.target_weight, t)]);
            assert_eq!(
                response
                    .workout_state
                    .as_ref()
                    .map(|w| w.effort_question_set_id.as_str()),
                Some(""),
                "only the lift's last set with a target asks"
            );
            t += 200_000;
        }
        let last = sets.last().unwrap().clone();
        let response = batch(
            &mut app,
            vec![complete_set(&last, 8, last.target_weight, t)],
        );
        assert_eq!(
            response
                .workout_state
                .as_ref()
                .map(|w| w.effort_question_set_id.clone()),
            Some(last.id.clone())
        );
        let answer = |id: &str| {
            mutation(Mutation::AnswerEffort(AnswerEffortRequest {
                workout_id: started.id.clone(),
                proposed_set_id: id.to_string(),
                reps_left: RepsLeft::TwoToFour as i32,
            }))
        };
        batch(&mut app, vec![answer(&sets[0].id)]);
        let record = app.account.workout(&started.id).unwrap();
        assert!(
            record.completed_sets.iter().all(|c| c.reps_left == 0),
            "not its question"
        );
        let response = batch(&mut app, vec![answer(&last.id)]);
        assert_eq!(
            response
                .workout_state
                .as_ref()
                .map(|w| w.effort_question_set_id.as_str()),
            Some("")
        );
        let record = app.account.workout(&started.id).unwrap();
        let kept = record
            .completed_sets
            .iter()
            .find(|c| c.proposed_set_id == last.id)
            .unwrap();
        assert_eq!(kept.reps_left, RepsLeft::TwoToFour as i32);
    }

    /// A new working weight moves each set to its own share of it.
    #[test]
    fn a_new_weight_keeps_each_share() {
        let mut app = trained(&[("squat", 200.0)]);
        scheme_on(&mut app, "squat", "top_backoff");
        let started = start(&mut app, &["squat"]);
        batch(
            &mut app,
            vec![mutation(Mutation::AdjustExerciseWeight(
                AdjustExerciseWeightRequest {
                    workout_id: started.id.clone(),
                    exercise: "squat".into(),
                    working_weight: 300.0,
                    ..Default::default()
                },
            ))],
        );
        let record = app.account.workout(&started.id).unwrap();
        let sets = working(&record.proposed_sets, "squat");
        assert_eq!(sets[0].target_weight, 300.0);
        assert!(
            sets[1..].iter().all(|s| s.target_weight == 255.0),
            "{sets:?}"
        );
    }

    /// A lift counted in seconds, on each side, with a tempo: every set
    /// says so.
    #[test]
    fn a_timed_lift_says_what_it_counts() {
        let mut app = trained(&[]);
        let mut p = current(&app);
        for e in p.exercises.iter_mut().filter(|e| e.key == "plank") {
            e.measure = Measure::Seconds;
            e.per_side = true;
            e.tempo = "hold".into();
        }
        set_program(&mut app, &p);
        let started = start(&mut app, &["plank"]);
        let d = decision(&started, "plank");
        assert_eq!(d.measure, schlift_core::pb::Measure::Seconds as i32);
        for set in started
            .proposed_sets
            .iter()
            .filter(|s| s.exercise == "plank")
        {
            assert_eq!(set.measure, schlift_core::pb::Measure::Seconds as i32);
            assert!(set.per_side && set.tempo == "hold");
        }
    }

    /// Drops don't judge the session: a drop with one rep still leaves a
    /// session where every main set was hit, and they count half a set
    /// toward the week.
    #[test]
    fn drops_count_half_and_judge_nothing() {
        let mut app = trained(&[("bench_press", 150.0)]);
        scheme_on(&mut app, "bench_press", "drop_finish");
        let before = home(&mut app)
            .volume
            .iter()
            .find(|v| v.key == "chest")
            .map_or(0.0, |v| v.completed_sets_7d);
        let started = start(&mut app, &["bench_press"]);
        let mains = working(&started.proposed_sets, "bench_press")
            .iter()
            .filter(|s| role(s) == SetRole::Unspecified)
            .count() as f32;
        finish(
            &mut app,
            &started,
            |s| {
                if role(s) == SetRole::Drop {
                    1
                } else {
                    s.target_reps
                }
            },
            NOW,
        );
        let after = home(&mut app)
            .volume
            .iter()
            .find(|v| v.key == "chest")
            .map_or(0.0, |v| v.completed_sets_7d);
        assert!(
            (after - before - (mains + 2.0 * 0.5)).abs() < 1e-3,
            "{before} → {after}"
        );
        let record = app.account.workout(&started.id).unwrap();
        let outcome = &schlift_core::exercise_progress::session_outcomes(record)["bench_press"];
        assert!(outcome.all_hit(), "{outcome:?}");
    }
}

/// A hold climbs by its `rep_step`: seconds at a time, not one.
mod rep_step {
    use super::*;
    use schlift_core::program::{Measure, Program, Progression, Reps, Settings};

    #[test]
    fn a_double_climbs_by_its_step() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let mut p: Program = (*app.account.program).clone();
        for e in p.exercises.iter_mut().filter(|e| e.key == "plank") {
            e.measure = Measure::Seconds;
            e.settings = Settings {
                sets: Some(3),
                reps: Some(Reps::Range(30, 60)),
                progression: Some(Progression::Double {
                    increment_lb: 0.0,
                    rep_step: 5,
                }),
                ..Default::default()
            };
        }
        app.call()
            .set_program(SetProgramRequest {
                program_json: p.to_json(),
                note: "holds".into(),
                author: "test".into(),
                ..Default::default()
            })
            .unwrap();
        import_session(&mut app, "plank", 0.0, 30, &[30, 30, 30], NOW - 2 * DAY);
        assert_eq!(plan(&app, "plank").reps, 35);
    }
}

mod body_weight {
    use super::*;

    fn record(
        app: &mut App,
        weight_kg: f32,
        measured_at_ms: i64,
        from_health: bool,
    ) -> Result<bool, CoreError> {
        app.call()
            .record_body_weight(RecordBodyWeightRequest {
                weight_kg,
                measured_at_ms,
                from_health,
                if_newer: from_health,
            })
            .map(|r| r.recorded)
    }

    fn readings(app: &App) -> Vec<(f32, i64, bool)> {
        app.view()
            .get_body_weight()
            .readings
            .iter()
            .map(|r| (r.weight_kg, r.measured_at_ms, r.from_health))
            .collect()
    }

    /// Every weight is kept, by when it was measured; the last is the
    /// person's weight, and the account folds the same from its events.
    #[test]
    fn every_weight_is_kept_by_when_it_was_measured() {
        let mut app = App::new();
        assert!(readings(&app).is_empty());
        assert_eq!(record(&mut app, 82.0, NOW - DAY, false), Ok(true));
        assert_eq!(record(&mut app, 81.5, NOW, true), Ok(true));
        // Entered for a time before the latest: it goes in its place.
        assert_eq!(record(&mut app, 83.0, NOW - 2 * DAY, false), Ok(true));
        assert_eq!(
            readings(&app),
            vec![
                (83.0, NOW - 2 * DAY, false),
                (82.0, NOW - DAY, false),
                (81.5, NOW, true),
            ]
        );
        // No time given: now.
        app.now_ms = NOW + DAY;
        assert_eq!(record(&mut app, 81.0, 0, false), Ok(true));
        assert_eq!(readings(&app).last(), Some(&(81.0, NOW + DAY, false)));
        // A snapshot keeps them.
        let written = schlift_core::snapshot::snapshot(&app.account, 4);
        let (restored, _) = schlift_core::snapshot::restore(&written).unwrap();
        assert_eq!(restored, app.account);
    }

    /// Health's weight, read on every open and at every workout's start, is
    /// recorded only when it was measured after the latest one.
    #[test]
    fn healths_weight_is_recorded_only_when_newer() {
        let mut app = App::new();
        assert_eq!(record(&mut app, 80.0, NOW - DAY, true), Ok(true));
        assert_eq!(record(&mut app, 80.0, NOW - DAY, true), Ok(false), "again");
        let logged = app.log.len();
        // The person entered one since: Health's older one doesn't count.
        assert_eq!(record(&mut app, 79.0, NOW, false), Ok(true));
        assert_eq!(record(&mut app, 80.5, NOW - DAY / 2, true), Ok(false));
        assert_eq!(app.log.len(), logged + 1, "only the one entered");
        assert_eq!(record(&mut app, 78.5, NOW + 1, true), Ok(true));
        assert_eq!(readings(&app).last(), Some(&(78.5, NOW + 1, true)));
    }

    /// The same weight at the same time is kept once, from this phone or
    /// (folded) from two.
    #[test]
    fn the_same_reading_is_kept_once() {
        let mut app = App::new();
        assert_eq!(record(&mut app, 90.0, NOW, false), Ok(true));
        assert_eq!(record(&mut app, 90.0, NOW, false), Ok(false));
        let twice: Vec<Event> = [app.log[0].clone(), app.log[0].clone()]
            .into_iter()
            .enumerate()
            .map(|(n, mut e)| {
                e.id = format!("phone-{n}");
                e
            })
            .collect();
        assert_eq!(Account::fold(&twice).body_weights.len(), 1);
    }

    #[test]
    fn a_weight_out_of_range_is_refused() {
        let mut app = App::new();
        for kg in [0.0, -70.0, 651.0, f32::NAN, f32::INFINITY] {
            assert!(record(&mut app, kg, NOW, false).is_err(), "{kg}");
        }
        assert!(app.log.is_empty());
    }

    /// A weight is the person's own: never sent to whoever they train with.
    #[test]
    fn a_weight_is_not_shared_with_partners() {
        let mut app = App::new();
        record(&mut app, 75.0, NOW, false).unwrap();
        assert!(matches!(app.log[0].fact, Fact::BodyWeightMeasured(_)));
        assert!(!schlift_core::session::shared_with_partners(
            &app.log[0].fact
        ));
    }
}

mod body_measures {
    use super::*;

    fn add(app: &mut App, name: &str, unit: &str) -> Result<String, CoreError> {
        app.call()
            .add_body_measure(AddBodyMeasureRequest {
                name: name.into(),
                unit: unit.into(),
            })
            .map(|r| r.id)
    }

    fn measure(
        app: &mut App,
        weight_kg: f32,
        values: &[(&str, f32)],
    ) -> Result<RecordMeasurementsResponse, CoreError> {
        app.call().record_measurements(RecordMeasurementsRequest {
            measured_at_ms: 0,
            weight_kg,
            values: values
                .iter()
                .map(|(id, value)| BodyMeasureValue {
                    id: id.to_string(),
                    value: *value,
                })
                .collect(),
        })
    }

    /// A measure as seen: its name, its unit and its readings (when, value).
    type Seen = (String, String, Vec<(i64, f32)>);

    fn measures(app: &App) -> Vec<Seen> {
        app.view()
            .get_body_measures()
            .measures
            .into_iter()
            .map(|m| {
                let readings = m
                    .readings
                    .iter()
                    .map(|r| (r.measured_at_ms, r.value))
                    .collect();
                (m.name, m.unit, readings)
            })
            .collect()
    }

    /// Measures are the person's own: added by name and unit (trimmed),
    /// renamed, measured together with the weight at one time, and taken
    /// away; the account folds the same from its events, and a snapshot
    /// keeps them.
    #[test]
    fn measures_are_added_measured_renamed_and_removed() {
        let mut app = App::new();
        let waist = add(&mut app, " Waist ", " cm").unwrap();
        let arm = add(&mut app, "Arm", "cm").unwrap();
        measure(&mut app, 80.0, &[(&waist, 84.5), (&arm, 37.0)]).unwrap();
        app.now_ms = NOW + DAY;
        measure(&mut app, 0.0, &[(&waist, 83.0)]).unwrap();
        app.call()
            .edit_body_measure(EditBodyMeasureRequest {
                id: arm.clone(),
                name: "Left arm".into(),
                unit: "in".into(),
            })
            .unwrap();
        assert_eq!(
            measures(&app),
            vec![
                (
                    "Waist".into(),
                    "cm".into(),
                    vec![(NOW, 84.5), (NOW + DAY, 83.0)]
                ),
                ("Left arm".into(), "in".into(), vec![(NOW, 37.0)]),
            ]
        );
        // The weight went in with them, as one entered.
        let weights = app.view().get_body_weight().readings;
        assert_eq!(weights.len(), 1);
        assert_eq!(
            (weights[0].weight_kg, weights[0].measured_at_ms),
            (80.0, NOW)
        );
        assert!(!weights[0].from_health);

        app.call()
            .remove_body_measure(RemoveBodyMeasureRequest { id: arm })
            .unwrap();
        assert_eq!(measures(&app).len(), 1);
        assert_eq!(Account::fold(&app.log), app.account);
        let written = schlift_core::snapshot::snapshot(&app.account, 9);
        let (restored, _) = schlift_core::snapshot::restore(&written).unwrap();
        assert_eq!(restored, app.account);
        // None of it goes to whoever they train with.
        assert!(app
            .log
            .iter()
            .all(|e| !schlift_core::session::shared_with_partners(&e.fact)));
    }

    #[test]
    fn a_name_is_needed_and_used_once() {
        let mut app = App::new();
        assert!(add(&mut app, "  ", "cm").is_err());
        assert!(add(&mut app, &"x".repeat(41), "").is_err());
        assert!(add(&mut app, "Waist", &"u".repeat(13)).is_err());
        let waist = add(&mut app, "Waist", "cm").unwrap();
        assert!(add(&mut app, "waist", "in").is_err(), "in any case");
        let hips = add(&mut app, "Hips", "").unwrap();
        let rename = |app: &mut App, id: &str, name: &str| {
            app.call().edit_body_measure(EditBodyMeasureRequest {
                id: id.into(),
                name: name.into(),
                unit: "cm".into(),
            })
        };
        assert!(rename(&mut app, &hips, "WAIST").is_err());
        assert!(rename(&mut app, &waist, "WAIST").is_ok(), "its own name");
        assert!(rename(&mut app, "nope", "Neck").is_err());
        assert_eq!(app.log.len(), 3);
    }

    /// A measurement is all or nothing: one bad value records none of it,
    /// the weight included.
    #[test]
    fn a_bad_measurement_records_nothing() {
        let mut app = App::new();
        let waist = add(&mut app, "Waist", "cm").unwrap();
        let logged = app.log.len();
        assert!(measure(&mut app, 0.0, &[]).is_err(), "nothing measured");
        assert!(measure(&mut app, 80.0, &[(&waist, f32::NAN)]).is_err());
        assert!(measure(&mut app, 80.0, &[("nope", 1.0)]).is_err());
        assert!(measure(&mut app, 80.0, &[(&waist, 1.0), (&waist, 2.0)]).is_err());
        assert!(measure(&mut app, 700.0, &[(&waist, 1.0)]).is_err());
        assert_eq!(app.log.len(), logged);
        // The weight alone is enough.
        measure(&mut app, 80.0, &[]).unwrap();
        assert_eq!(app.log.len(), logged + 1);
    }
}

mod records {
    use super::*;

    const DAY: i64 = 86_400_000;

    fn records(app: &App, workout_id: &str) -> Vec<(RecordKind, String, f64, f64)> {
        app.view()
            .get_workout(GetWorkoutRequest {
                workout_id: workout_id.to_string(),
            })
            .unwrap()
            .records
            .into_iter()
            .map(|r| (r.kind(), r.exercise, r.value, r.previous))
            .collect()
    }

    fn heaviest(app: &App, workout_id: &str) -> Option<(f64, f64)> {
        records(app, workout_id)
            .into_iter()
            .find(|r| r.0 == RecordKind::Heaviest)
            .map(|r| (r.2, r.3))
    }

    /// A workout's records are against the workouts before it: a best
    /// beaten later is still a record of the workout that set it, a lift's
    /// first session sets none, and one below an earlier best sets no
    /// heaviest.
    #[test]
    fn a_record_stays_one_after_it_is_beaten() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let start = 1_700_000_000_000;
        let first = import_session(&mut app, "squat", 100.0, 5, &[5, 5, 5], start);
        let pr = import_session(&mut app, "squat", 120.0, 5, &[5, 5, 5], start + DAY);
        let lower = import_session(&mut app, "squat", 110.0, 5, &[5, 5, 5], start + 2 * DAY);

        assert!(records(&app, &first).is_empty());
        assert_eq!(heaviest(&app, &pr), Some((120.0, 100.0)));
        assert_eq!(heaviest(&app, &lower), None);
        let kinds: Vec<RecordKind> = records(&app, &pr).iter().map(|r| r.0).collect();
        assert!(kinds.contains(&RecordKind::LiftVolume));
        assert!(kinds.contains(&RecordKind::WorkoutVolume));

        let later = import_session(&mut app, "squat", 130.0, 5, &[5, 5, 5], start + 3 * DAY);
        assert_eq!(heaviest(&app, &later), Some((130.0, 120.0)));
        assert_eq!(heaviest(&app, &pr), Some((120.0, 100.0)));
    }

    /// More reps at a weight as heavy as any before is a reps record.
    #[test]
    fn more_reps_at_the_same_weight_is_a_record() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let start = 1_700_000_000_000;
        import_session(&mut app, "squat", 100.0, 5, &[5, 5, 5], start);
        let more = import_session(&mut app, "squat", 100.0, 8, &[8, 5, 5], start + DAY);
        let reps = records(&app, &more)
            .into_iter()
            .find(|r| r.0 == RecordKind::Reps)
            .map(|r| (r.2, r.3));
        assert_eq!(reps, Some((8.0, 5.0)));
    }
}

/// Phases: added, they run from now; Home says where they are; "deload
/// now" runs the deload (lighter, and moving no max), then back.
mod phases {
    use super::*;
    use schlift_core::program::{Phase, Program, Reps, Settings};

    fn with_phases(app: &mut App) {
        let mut p: Program = (*app.account.program).clone();
        p.phases = vec![
            Phase {
                id: "volume".into(),
                name: "Volume".into(),
                weeks: 4,
                scale: 1.0,
                settings: Settings {
                    reps: Some(Reps::Range(10, 12)),
                    ..Default::default()
                },
                lifts: Default::default(),
            },
            Phase {
                id: "strength".into(),
                name: "Strength".into(),
                weeks: 3,
                scale: 1.0,
                settings: Settings {
                    reps: Some(Reps::One(3)),
                    sets: Some(5),
                    ..Default::default()
                },
                lifts: Default::default(),
            },
        ];
        let set = app
            .call()
            .set_program(SetProgramRequest {
                program_json: p.to_json(),
                note: "phases".into(),
                author: "app".into(),
                utc_offset_seconds: Some(36_000),
            })
            .unwrap();
        assert!(set.problems.iter().all(|p| !p.error), "{:?}", set.problems);
    }

    #[test]
    fn phases_run_from_when_they_are_added() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        assert!(home(&mut app).phase.is_none(), "no phases, nothing shown");
        with_phases(&mut app);
        let phase = home(&mut app).phase.unwrap();
        assert_eq!(
            (phase.name.as_str(), phase.week, phase.weeks),
            ("Volume", 1, 4)
        );
        assert_eq!(phase.next_name, "Strength");
        assert_eq!(plan(&app, "barbell_curl").reps, 10, "the phase's reps");
        // Started on: the phase's settings.
        app.call()
            .start_phase(StartPhaseRequest {
                phase_id: "strength".into(),
                ..Default::default()
            })
            .unwrap();
        let curl = plan(&app, "barbell_curl");
        assert_eq!((curl.sets, curl.reps), (5, 3));
        assert_eq!(curl.phase_id, "strength");
        let state = Account::fold(&app.log);
        assert_eq!(state.phase_start, app.account.phase_start, "it folds");
    }

    #[test]
    fn a_deload_now_is_lighter_then_back() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 8, &[8, 8, 8], NOW - 2 * DAY);
        with_phases(&mut app);
        let before = plan(&app, "squat");
        let status = app
            .call()
            .start_phase(StartPhaseRequest {
                deload: true,
                ..Default::default()
            })
            .unwrap()
            .phase
            .unwrap();
        assert!(status.detour);
        assert_eq!(status.next_name, "Volume", "back where it was");
        let light = plan(&app, "squat");
        assert_eq!(light.scale, 0.6);
        assert!(
            light.weight < before.weight * 0.7,
            "{} after {}",
            light.weight,
            before.weight
        );
        assert!(matches!(
            app.call().start_phase(StartPhaseRequest {
                deload: true,
                ..Default::default()
            }),
            Err(CoreError::FailedPrecondition(_))
        ));
    }

    fn set_phases(app: &mut App, phases: Vec<Phase>) -> Vec<ProgramProblem> {
        let mut p: Program = (*app.account.program).clone();
        p.phases = phases;
        app.call()
            .set_program(SetProgramRequest {
                program_json: p.to_json(),
                note: "x".into(),
                author: "app".into(),
                utc_offset_seconds: Some(36_000),
            })
            .unwrap()
            .problems
    }

    fn deload_now(app: &mut App) {
        app.call()
            .start_phase(StartPhaseRequest {
                deload: true,
                ..Default::default()
            })
            .unwrap();
    }

    /// A deload over long ago stays over: taking a phase away moves the
    /// phases on, it doesn't start the deload again.
    #[test]
    fn a_deload_long_over_isnt_started_again() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        with_phases(&mut app);
        deload_now(&mut app);
        app.now_ms += 21 * DAY;
        assert!(!home(&mut app).phase.unwrap().detour);
        let kept = app.account.program.phases[1..].to_vec();
        set_phases(&mut app, kept);
        let phase = home(&mut app).phase.unwrap();
        assert_eq!((phase.name.as_str(), phase.detour), ("Strength", false));
    }

    /// Phases added after a deload without them run from the first, not
    /// as another deload.
    #[test]
    fn phases_added_after_a_deload_start_plainly() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        deload_now(&mut app);
        app.now_ms += 30 * DAY;
        with_phases(&mut app);
        let phase = home(&mut app).phase.unwrap();
        assert_eq!((phase.name.as_str(), phase.detour), ("Volume", false));
    }

    /// The phase a running deload returns to taken away: the deload runs
    /// on as it was (its weeks not started again), said first.
    #[test]
    fn a_running_deload_runs_on_when_its_return_goes() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        with_phases(&mut app);
        deload_now(&mut app);
        let started = app.account.phase_start.clone();
        app.now_ms += 3 * DAY;
        let kept = app.account.program.phases[1..].to_vec();
        let problems = set_phases(&mut app, kept);
        assert!(
            problems
                .iter()
                .any(|p| !p.error && p.message.contains("after it")),
            "{problems:?}"
        );
        assert_eq!(app.account.phase_start, started, "the deload as it was");
        assert!(home(&mut app).phase.unwrap().detour);
    }

    /// Taking away the phase running moves them on to the one after it,
    /// said first; not back to the first. Taking away another moves
    /// nothing.
    #[test]
    fn taking_away_the_phase_running_moves_on_not_back() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        with_phases(&mut app);
        let mut p: Program = (*app.account.program).clone();
        let mut peak = p.phases[1].clone();
        peak.id = "peak".into();
        peak.name = "Peak".into();
        p.phases.push(peak);
        let set = |app: &mut App, p: &Program| {
            app.call()
                .set_program(SetProgramRequest {
                    program_json: p.to_json(),
                    note: "x".into(),
                    author: "app".into(),
                    utc_offset_seconds: Some(36_000),
                })
                .unwrap()
                .problems
        };
        set(&mut app, &p);
        app.call()
            .start_phase(StartPhaseRequest {
                phase_id: "strength".into(),
                ..Default::default()
            })
            .unwrap();

        // Volume is first: without the move, that's where they'd go.
        p.phases.retain(|ph| ph.id != "strength");
        let problems = set(&mut app, &p);
        assert!(
            problems
                .iter()
                .any(|p| !p.error && p.path == "phases" && p.message.contains("Peak")),
            "{problems:?}"
        );
        assert_eq!(home(&mut app).phase.unwrap().name, "Peak");

        p.phases.retain(|ph| ph.id != "volume");
        let problems = set(&mut app, &p);
        assert!(problems.is_empty(), "{problems:?}");
        assert_eq!(home(&mut app).phase.unwrap().name, "Peak");
        let state = Account::fold(&app.log);
        assert_eq!(state.phase_start, app.account.phase_start, "it folds");
    }
}

mod changes {
    use super::*;
    use schlift_core::account::ChangeAnswer;
    use schlift_core::events::{ChangeOp, ChangeProposed, OverrideSet};
    use schlift_core::program::{Program, ProgramRef};
    use serde_json::json;

    fn from(app: &mut App, who: &str, ops: Vec<ChangeOp>) -> Result<String, CoreError> {
        from_over(app, who, ops, "")
    }

    /// `replacing`: the programme change of theirs they know waits.
    fn from_over(
        app: &mut App,
        who: &str,
        ops: Vec<ChangeOp>,
        replacing: &str,
    ) -> Result<String, CoreError> {
        app.call().propose_change(
            ChangeProposed {
                ops,
                note: "From me".into(),
                title: "A change".into(),
                from: format!("person:{who}"),
                from_name: who.into(),
                via: "Claude".into(),
                ..Default::default()
            },
            replacing,
        )
    }

    /// A programme change made as edits to the one now.
    fn edited(app: &App, edits: serde_json::Value) -> ChangeOp {
        let edits = edits.as_array().unwrap().clone();
        let doc = schlift_core::program::edit::apply(&app.account.program, &edits).unwrap();
        ChangeOp::SetProgram {
            program: ProgramRef::new(Program::parse(&doc.to_string()).unwrap()),
            edits,
            note: String::new(),
        }
    }

    /// One change to the workout under way.
    fn to_workout(id: &str, m: Mutation) -> ChangeOp {
        ChangeOp::Workout {
            workout_id: id.into(),
            mutations: vec![mutation(m)],
        }
    }

    fn by_hand(exercise: &str, weight: f32, reps: i32) -> ChangeOp {
        ChangeOp::SetByHand(OverrideSet {
            exercise: exercise.into(),
            weight,
            reps,
            sets: None,
        })
    }

    /// The account's programme, renamed: a whole programme to send.
    fn renamed(app: &App, name: &str) -> Program {
        Program {
            name: name.into(),
            ..(*app.account.program.0).clone()
        }
    }

    fn answer(app: &mut App, change_id: &str, accept: bool) -> AnswerChangeResponse {
        app.call()
            .answer_change(AnswerChangeRequest {
                change_id: change_id.into(),
                accept,
                ..Default::default()
            })
            .unwrap()
    }

    fn kinds_since(app: &App, from: usize) -> Vec<String> {
        app.log[from..]
            .iter()
            .map(|e| e.fact.name().to_string())
            .collect()
    }

    /// Accepted, a change records what doing it directly records, by the
    /// sender, then that it was accepted.
    #[test]
    fn accepted_a_change_records_what_doing_it_does() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let program = renamed(&app, "Sam's plan");
        let ops = vec![
            by_hand("squat", 225.0, 5),
            ChangeOp::BodyWeight {
                weight_kg: 80.0,
                measured_at_ms: 0,
            },
            ChangeOp::SetProgram {
                program: ProgramRef::new(program.clone()),
                edits: Vec::new(),
                note: String::new(),
            },
        ];
        let id = from(&mut app, "Sam", ops).unwrap();
        assert!(app.account.overrides.is_empty(), "nothing changes yet");
        assert_eq!(app.view().get_changes().pending, 1);
        let logged = app.log.len();
        assert_eq!(answer(&mut app, &id, true).problem, "");
        let accepted = kinds_since(&app, logged);

        let mut direct = App::new();
        onboard(&mut direct, WeightUnit::Lb);
        let logged_direct = direct.log.len();
        direct
            .call()
            .set_override(SetOverrideRequest {
                exercise: "squat".into(),
                weight: 225.0,
                reps: 5,
                sets: None,
            })
            .unwrap();
        direct
            .call()
            .record_body_weight(RecordBodyWeightRequest {
                weight_kg: 80.0,
                measured_at_ms: NOW,
                ..Default::default()
            })
            .unwrap();
        let program = renamed(&direct, "Sam's plan");
        direct
            .call()
            .record_program(program, "person:Sam", "From me")
            .unwrap();
        // One fact: the answer, carrying what doing it by hand records.
        assert_eq!(accepted, ["ChangeAnswered"]);
        let Fact::ChangeAnswered(answered) = &app.log.last().unwrap().fact else {
            unreachable!()
        };
        let carried: Vec<String> = answered
            .facts
            .iter()
            .map(|f| f.name().to_string())
            .collect();
        assert_eq!(carried, kinds_since(&direct, logged_direct));
        assert_eq!(app.account.overrides, direct.account.overrides);
        assert_eq!(app.account.body_weights, direct.account.body_weights);
        let set = app.account.programs.last().unwrap();
        assert_eq!(
            (
                set.author.as_str(),
                set.note.as_str(),
                set.program.name.as_str()
            ),
            ("person:Sam", "From me", "Sam's plan")
        );
        let shown = &app.view().changes()[0];
        assert_eq!(shown.state, ChangeState::Accepted as i32);
        assert!(app
            .call()
            .answer_change(AnswerChangeRequest {
                change_id: id,
                accept: false,
                ..Default::default()
            })
            .is_err());
    }

    #[test]
    fn declined_a_change_records_only_the_answer() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let id = from(&mut app, "Sam", vec![by_hand("squat", 225.0, 5)]).unwrap();
        let before = app.account.clone();
        let logged = app.log.len();
        answer(&mut app, &id, false);
        assert_eq!(kinds_since(&app, logged), ["ChangeAnswered"]);
        assert_eq!(app.account.overrides, before.overrides);
        assert_eq!(app.view().changes()[0].state, ChangeState::Declined as i32);
    }

    /// One op that no longer applies: nothing of the change is recorded,
    /// and the answer says why.
    #[test]
    fn a_change_is_accepted_whole_or_not_at_all() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let workout = import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        let id = from(
            &mut app,
            "Sam",
            vec![
                by_hand("bench_press", 135.0, 5),
                ChangeOp::Discard {
                    workout_id: workout.clone(),
                },
            ],
        )
        .unwrap();
        app.call()
            .discard_workout(DiscardWorkoutRequest {
                workout_id: workout,
            })
            .unwrap();
        assert!(!app.view().changes()[0].problem.is_empty());
        let logged = app.log.len();
        let answered = answer(&mut app, &id, true);
        assert!(!answered.problem.is_empty());
        assert_eq!(app.log.len(), logged, "nothing recorded");
        assert!(!app.account.overrides.contains_key("bench_press"));
        assert_eq!(app.view().get_changes().pending, 1, "still waiting");
    }

    /// Accepted on a phone that hadn't heard the change was withdrawn: the
    /// answer and everything it does fold as nothing.
    #[test]
    fn an_accept_after_a_withdrawal_does_nothing() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let id = from(&mut app, "Sam", vec![by_hand("squat", 225.0, 5)]).unwrap();
        let mut phone = App {
            account: app.account.clone(),
            now_ms: app.now_ms,
            log: app.log.clone(),
        };
        assert_eq!(answer(&mut phone, &id, true).problem, "");
        assert!(!phone.account.overrides.is_empty());
        app.call().withdraw_changes("person:Sam").unwrap();
        let late = phone.log.last().unwrap().clone();
        assert!(app.account.replay(&late).is_some(), "already answered");
        assert!(app.account.overrides.is_empty(), "nothing it does lands");
    }

    /// Several answered together are answered in order, each on its own: one
    /// that doesn't apply goes on waiting and says why.
    #[test]
    fn changes_accepted_together_land_each_on_its_own() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let fits = from(&mut app, "Sam", vec![by_hand("squat", 225.0, 5)]).unwrap();
        let workout = import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        let gone = from(
            &mut app,
            "Sam",
            vec![ChangeOp::Discard {
                workout_id: workout.clone(),
            }],
        )
        .unwrap();
        app.call()
            .discard_workout(DiscardWorkoutRequest {
                workout_id: workout,
            })
            .unwrap();
        let both = app
            .call()
            .answer_change(AnswerChangeRequest {
                change_ids: vec![gone.clone(), fits],
                accept: true,
                ..Default::default()
            })
            .unwrap();
        assert!(!both.problem.is_empty());
        assert!(app.account.overrides.contains_key("squat"), "this one did");
        let left = app.view().get_changes();
        assert_eq!((left.pending, &left.changes[0].id), (1, &gone));
    }

    /// A programme edited in the app since a new one was sent counts as
    /// changed since, as one set does.
    #[test]
    fn a_programme_edited_since_is_moved() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let program = ProgramRef::new(renamed(&app, "Sam's"));
        from(
            &mut app,
            "Sam",
            vec![ChangeOp::SetProgram {
                program,
                edits: Vec::new(),
                note: String::new(),
            }],
        )
        .unwrap();
        assert!(!app.view().changes()[0].program_moved);
        let template = app.account.program.workouts[0].id.clone();
        app.call()
            .delete_template(DeleteTemplateRequest {
                template_id: template,
            })
            .unwrap();
        assert!(app.view().changes()[0].program_moved);
    }

    #[test]
    fn a_discard_accepted_says_who() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let workout = import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        let id = from(
            &mut app,
            "Sam",
            vec![ChangeOp::Discard {
                workout_id: workout.clone(),
            }],
        )
        .unwrap();
        let lines = &app.view().changes()[0].steps[0].lines;
        assert!(lines[0].ends_with(": Deleted"), "{lines:?}");
        assert_eq!(answer(&mut app, &id, true).problem, "");
        assert!(app.account.workout(&workout).is_none());
        let discarded = app
            .log
            .iter()
            .find_map(|e| match &e.fact {
                Fact::ChangeAnswered(a) => a.facts.iter().find_map(|f| match f {
                    Fact::WorkoutDiscarded(d) => Some(d.clone()),
                    _ => None,
                }),
                _ => None,
            })
            .unwrap();
        assert_eq!(discarded.author, "person:Sam");
    }

    /// Nobody is asked about a change that can't be made, nor about who
    /// they train with.
    #[test]
    fn a_change_must_apply_when_sent() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        assert!(from(&mut app, "Sam", vec![by_hand("no_such_lift", 100.0, 5)]).is_err());
        assert!(from(&mut app, "Sam", vec![]).is_err());
        let started = start(&mut app, &["squat"]);
        let join = to_workout(
            &started.id,
            Mutation::SetSession(SetWorkoutSessionRequest {
                workout_id: started.id.clone(),
                session_id: "theirs".into(),
            }),
        );
        assert!(from(&mut app, "Sam", vec![join]).is_err());
        assert!(app.account.changes.is_empty());
    }

    /// Each sender has room of their own: friends, however many, never keep
    /// out the person's own assistant.
    #[test]
    fn each_sender_can_only_have_so_many_waiting() {
        use schlift_core::api::MAX_WAITING_PER_SENDER;
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        for friend in 0..4 {
            for _ in 0..MAX_WAITING_PER_SENDER {
                let op = by_hand("squat", 100.0, 5);
                from(&mut app, &format!("friend{friend}"), vec![op]).unwrap();
            }
        }
        assert!(matches!(
            from(&mut app, "friend0", vec![by_hand("squat", 200.0, 5)]),
            Err(CoreError::FailedPrecondition(_))
        ));
        from(&mut app, "me", vec![by_hand("squat", 100.0, 5)]).unwrap();
        // Answering makes room.
        let id = app.view().changes()[0].id.clone();
        answer(&mut app, &id, false);
        from(&mut app, "friend0", vec![by_hand("squat", 100.0, 5)]).unwrap();
    }

    #[test]
    fn a_new_programme_replaces_the_one_waiting_from_the_same_sender() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let set_program = |name: &str, app: &App| ChangeOp::SetProgram {
            program: ProgramRef::new(renamed(app, name)),
            edits: Vec::new(),
            note: String::new(),
        };
        let op = set_program("One", &app);
        let first = from(&mut app, "Sam", vec![op]).unwrap();
        let op = set_program("Alex's", &app);
        let theirs = from(&mut app, "Alex", vec![op]).unwrap();
        let weights = from(&mut app, "Sam", vec![by_hand("squat", 100.0, 5)]).unwrap();
        let op = set_program("Two", &app);
        // Not knowing the first waits, the second would silently undo it.
        let refused = from(&mut app, "Sam", vec![op.clone()]).unwrap_err();
        assert!(refused.to_string().contains(&first), "{refused}");
        assert!(from_over(&mut app, "Sam", vec![op.clone()], "other").is_err());
        assert_eq!(app.view().get_changes().pending, 3, "nothing withdrawn");
        let second = from_over(&mut app, "Sam", vec![op], &first).unwrap();
        let state = |app: &App, id: &str| {
            app.account
                .changes
                .iter()
                .find(|c| c.id == id)
                .unwrap()
                .answer
                .map(|(a, _)| a)
        };
        assert_eq!(state(&app, &first), Some(ChangeAnswer::Withdrawn));
        assert_eq!(state(&app, &theirs), None, "another sender's stays");
        assert_eq!(state(&app, &weights), None, "not a programme: stays");
        assert_eq!(state(&app, &second), None);
        assert_eq!(app.view().get_changes().pending, 3);
    }

    #[test]
    fn taking_access_away_withdraws_what_they_sent() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        from(&mut app, "Sam", vec![by_hand("squat", 100.0, 5)]).unwrap();
        from(&mut app, "Sam", vec![by_hand("bench_press", 100.0, 5)]).unwrap();
        let kept = from(&mut app, "Alex", vec![by_hand("squat", 100.0, 5)]).unwrap();
        assert_eq!(app.call().withdraw_changes("person:Sam").unwrap(), 2);
        let changes = app.view().get_changes();
        assert_eq!(changes.pending, 1);
        assert_eq!(changes.changes[0].id, kept);
        assert!(changes.changes[1..]
            .iter()
            .all(|c| c.state == ChangeState::Withdrawn as i32));
        assert_eq!(app.call().withdraw_changes("person:Sam").unwrap(), 0);
    }

    /// A weight change to a lift part done says what it is now and from
    /// which set, and names the lift it changes.
    #[test]
    fn a_weight_change_mid_lift_says_from_which_set() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 86_400_000);
        let started = start(&mut app, &["squat"]);
        let sets = working(&started.proposed_sets, "squat");
        assert!(sets.len() >= 3, "{sets:?}");
        let now = sets[0].target_weight;
        for set in &sets[..2] {
            app.call()
                .append_workout_mutations(AppendWorkoutMutationsRequest {
                    mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                        workout_id: started.id.clone(),
                        proposed_set_id: set.id.clone(),
                        actual_reps: 5,
                        actual_weight: set.target_weight,
                        completed_at_ms: NOW,
                    }))],
                })
                .unwrap();
        }
        let heavier = ChangeOp::Workout {
            workout_id: started.id.clone(),
            mutations: vec![mutation(Mutation::AdjustExerciseWeight(
                AdjustExerciseWeightRequest {
                    workout_id: started.id.clone(),
                    exercise: "squat".into(),
                    working_weight: now + 20.0,
                    target_reps: 5,
                    sets: 0,
                },
            ))],
        };
        from(&mut app, "Sam", vec![heavier]).unwrap();
        let step = &app.view().changes()[0].steps[0];
        assert_eq!(
            step.lines,
            [format!(
                "Squat: {} → {} lb, 5 reps from set 3",
                now,
                now + 20.0
            )]
        );
    }

    /// What the app's card says of a change of [`mutations`] to the
    /// workout under way, sent and then declined.
    fn lines_of(app: &mut App, workout_id: &str, mutations: Vec<Mutation>) -> Vec<String> {
        let op = ChangeOp::Workout {
            workout_id: workout_id.into(),
            mutations: mutations.into_iter().map(mutation).collect(),
        };
        let id = from(app, "Sam", vec![op]).unwrap();
        let lines = app.view().changes()[0].steps[0].lines.clone();
        answer(app, &id, false);
        lines
    }

    /// A workout of squat, bench and deadlift, each done before (so laid
    /// out in full), its first squat set done at 200 lb.
    fn part_done(app: &mut App) -> StartWorkoutResponse {
        for lift in ["squat", "bench_press", "deadlift"] {
            import_session(app, lift, 200.0, 5, &[5, 5, 5], NOW - DAY);
        }
        let started = start(app, &["squat", "bench_press", "deadlift"]);
        let first = working(&started.proposed_sets, "squat")[0].clone();
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(Mutation::CompleteSet(CompleteSetRequest {
                    workout_id: started.id.clone(),
                    proposed_set_id: first.id,
                    actual_reps: 5,
                    actual_weight: 200.0,
                    completed_at_ms: NOW,
                }))],
            })
            .unwrap();
        started
    }

    /// A weight change says the weight now and the new one, and the sets
    /// and reps only where they change.
    #[test]
    fn a_weight_change_says_only_what_it_changes() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = part_done(&mut app);
        let id = started.id.as_str();
        let now = working(&started.proposed_sets, "bench_press")[0].target_weight;
        let mut adjusted = |weight: f32, sets: i32, reps: i32| {
            let change = Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
                workout_id: id.into(),
                exercise: "bench_press".into(),
                working_weight: weight,
                target_reps: reps,
                sets,
            });
            lines_of(&mut app, id, vec![change])
        };
        let name = "Bench Press";
        let heavier = now + 10.0;
        assert_eq!(
            adjusted(heavier, 0, 0),
            [format!("{name}: {now} → {heavier} lb")]
        );
        assert_eq!(
            adjusted(heavier, 0, 3),
            [format!("{name}: {now} → {heavier} lb, 3 reps")]
        );
        assert_eq!(
            adjusted(heavier, 4, 0),
            [format!("{name}: {now} → {heavier} lb, 4 sets")]
        );
        assert_eq!(
            adjusted(heavier, 4, 3),
            [format!("{name}: {now} → {heavier} lb, 4 × 3")]
        );
        assert_eq!(
            adjusted(now, 4, 3),
            [format!("{name}: {now} lb, 4 × 3")],
            "the same weight is said once"
        );
    }

    /// In the person's own unit, both weights.
    #[test]
    fn a_weight_change_is_said_in_kilos_to_who_lifts_in_them() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Kg);
        let started = part_done(&mut app);
        let lines = lines_of(
            &mut app,
            &started.id,
            vec![Mutation::AdjustExerciseWeight(
                AdjustExerciseWeightRequest {
                    workout_id: started.id.clone(),
                    exercise: "bench_press".into(),
                    working_weight: 264.554_7,
                    target_reps: 5,
                    sets: 3,
                },
            )],
        );
        let line = lines[0].as_str();
        assert!(line.starts_with("Bench Press: "), "{line}");
        assert!(line.ends_with(" → 120 kg, 3 × 5"), "{line}");
        assert_eq!(line.matches("kg").count(), 1, "{line}");
    }

    /// Lifts put in, taken out, moved, joined and parted, and warm-ups
    /// left out: what it's about, then what becomes of it.
    #[test]
    fn a_change_to_the_lifts_says_what_becomes_of_each() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = part_done(&mut app);
        let id = started.id.clone();
        let keys = |names: &[&str]| names.iter().map(|n| n.to_string()).collect::<Vec<_>>();
        let warmup = started
            .proposed_sets
            .iter()
            .find(|s| s.exercise == "deadlift" && s.warmup)
            .unwrap()
            .id
            .clone();
        let group = |names: &[&str]| {
            Mutation::GroupExercises(GroupExercisesRequest {
                workout_id: id.clone(),
                exercises: keys(names),
                rest_seconds: 60,
            })
        };
        let cases: Vec<(Mutation, &[&str])> = vec![
            (
                Mutation::AddExercises(AddExercisesRequest {
                    workout_id: id.clone(),
                    exercises: keys(&["overhead_press", "barbell_row"]),
                }),
                &["Overhead Press: Added", "Barbell Row: Added"],
            ),
            (
                Mutation::RemoveExercise(RemoveExerciseRequest {
                    workout_id: id.clone(),
                    exercise: "bench_press".into(),
                }),
                &["Bench Press: Removed"],
            ),
            (
                Mutation::ReorderExercises(ReorderExercisesRequest {
                    workout_id: id.clone(),
                    exercises: keys(&["deadlift", "bench_press"]),
                }),
                &["Order: Deadlift, Bench Press"],
            ),
            (
                group(&["bench_press", "deadlift"]),
                &["Superset: Bench Press + Deadlift"],
            ),
            (
                group(&["squat", "bench_press", "deadlift"]),
                &["Circuit: Squat + Bench Press + Deadlift"],
            ),
            (
                Mutation::SkipWarmups(SkipWarmupsRequest {
                    workout_id: id.clone(),
                    exercise: "deadlift".into(),
                    proposed_set_id: String::new(),
                }),
                &["Deadlift: No warm-ups"],
            ),
            (
                Mutation::SkipWarmups(SkipWarmupsRequest {
                    workout_id: id.clone(),
                    exercise: "deadlift".into(),
                    proposed_set_id: warmup,
                }),
                &["Deadlift warm-up: Skip"],
            ),
        ];
        for (change, said) in cases {
            assert_eq!(lines_of(&mut app, &id, vec![change]), said);
        }
        // Parted once joined.
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(group(&["bench_press", "deadlift"]))],
            })
            .unwrap();
        let parted = Mutation::UngroupExercises(UngroupExercisesRequest {
            workout_id: id.clone(),
            exercises: keys(&["bench_press", "deadlift"]),
        });
        assert_eq!(
            lines_of(&mut app, &id, vec![parted]),
            ["Ungroup: Bench Press, Deadlift"]
        );
    }

    /// One set changed is named by its lift and number, with each thing
    /// that changes about it.
    #[test]
    fn a_change_to_one_set_names_it_and_all_that_changes() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = part_done(&mut app);
        let id = started.id.clone();
        let second = working(&started.proposed_sets, "squat")[1].id.clone();
        let bare = SetPlan {
            proposed_set_id: second,
            ..Default::default()
        };
        let cases = [
            (
                SetPlan {
                    target_weight: Some(185.0),
                    target_reps: Some(8),
                    ..bare.clone()
                },
                "185 lb × 8",
            ),
            (
                SetPlan {
                    target_weight: Some(185.0),
                    ..bare.clone()
                },
                "185 lb",
            ),
            (
                SetPlan {
                    target_reps: Some(8),
                    ..bare.clone()
                },
                "8 reps",
            ),
            (
                SetPlan {
                    rest_seconds: Some(90),
                    amrap: Some(true),
                    target_rir: Some(2),
                    tempo: Some("3-1-1".into()),
                    ..bare.clone()
                },
                "rest 90 s, as many as you can, 2 in the tank, tempo 3-1-1",
            ),
            (
                SetPlan {
                    target_reps: Some(6),
                    target_rir: Some(-1),
                    ..bare.clone()
                },
                "6 reps, no effort target",
            ),
            (
                SetPlan {
                    skipped: Some(true),
                    ..bare.clone()
                },
                "skipped",
            ),
            (
                SetPlan {
                    cancelled: Some(true),
                    ..bare.clone()
                },
                "taken out",
            ),
        ];
        let plan = |set: SetPlan| {
            Mutation::PlanSets(PlanSetsRequest {
                workout_id: id.clone(),
                sets: vec![set],
            })
        };
        for (set, said) in cases {
            assert_eq!(
                lines_of(&mut app, &id, vec![plan(set)]),
                [format!("Squat set 2: {said}")]
            );
        }
        // Put back once skipped.
        let skipped = |skipped: bool| SetPlan {
            skipped: Some(skipped),
            ..bare.clone()
        };
        app.call()
            .append_workout_mutations(AppendWorkoutMutationsRequest {
                mutations: vec![mutation(plan(skipped(true)))],
            })
            .unwrap();
        assert_eq!(
            lines_of(&mut app, &id, vec![plan(skipped(false))]),
            ["Squat set 2: put back"]
        );
    }

    /// A done set corrected says which, and several things at once are a
    /// line each, in the order they were sent.
    #[test]
    fn a_done_set_corrected_and_several_changes_at_once() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = part_done(&mut app);
        let id = started.id.clone();
        let done = app.account.workout(&id).unwrap().completed_sets[0]
            .id
            .clone();
        let corrected = Mutation::EditCompletedSet(EditCompletedSetRequest {
            workout_id: id.clone(),
            completed_set_id: done,
            actual_reps: 4,
            actual_weight: 195.0,
        });
        let removed = Mutation::RemoveExercise(RemoveExerciseRequest {
            workout_id: id.clone(),
            exercise: "bench_press".into(),
        });
        assert_eq!(
            lines_of(&mut app, &id, vec![corrected, removed]),
            [
                "Squat set 1: Corrected to 195 lb × 4",
                "Bench Press: Removed"
            ]
        );
    }

    /// A change to the workout under way lapses when it ends: shown with
    /// why, and it can't be accepted, only dismissed.
    #[test]
    fn a_change_to_a_workout_lapses_when_it_ends() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat", "bench_press"]);
        let heavier = ChangeOp::Workout {
            workout_id: started.id.clone(),
            mutations: vec![mutation(Mutation::AdjustExerciseWeight(
                AdjustExerciseWeightRequest {
                    workout_id: started.id.clone(),
                    exercise: "squat".into(),
                    working_weight: 225.0,
                    target_reps: 5,
                    sets: 0,
                },
            ))],
        };
        let id = from(&mut app, "Sam", vec![heavier]).unwrap();
        let shown = &app.view().changes()[0];
        assert_eq!((shown.problem.as_str(), shown.lapsed), ("", false));
        assert_eq!(shown.steps[0].lines, ["Squat: 225 lb, 5 reps"]);
        app.call()
            .end_workout(EndWorkoutRequest {
                workout_id: started.id.clone(),
                ended_at_ms: NOW + 60_000,
                rating: None,
            })
            .unwrap();
        let shown = &app.view().changes()[0];
        assert!(shown.lapsed && !shown.problem.is_empty());
        let logged = app.log.len();
        assert!(!answer(&mut app, &id, true).problem.is_empty());
        assert_eq!(app.log.len(), logged);
        answer(&mut app, &id, false);
        assert_eq!(app.view().get_changes().pending, 0);
        // Their next one takes it away.
        from(&mut app, "Sam", vec![by_hand("squat", 100.0, 5)]).unwrap();
        let waiting: Vec<_> = app
            .view()
            .changes()
            .into_iter()
            .filter(|c| c.state == ChangeState::Unspecified as i32)
            .collect();
        assert_eq!(waiting.len(), 1);
        assert_ne!(waiting[0].id, id);
    }

    #[test]
    fn a_change_to_the_workout_under_way_accepted_changes_it() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat", "bench_press"]);
        let ops = vec![ChangeOp::Workout {
            workout_id: started.id.clone(),
            mutations: vec![
                mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
                    workout_id: started.id.clone(),
                    exercise: "bench_press".into(),
                })),
                mutation(Mutation::AdjustExerciseWeight(
                    AdjustExerciseWeightRequest {
                        workout_id: started.id.clone(),
                        exercise: "squat".into(),
                        working_weight: 225.0,
                        target_reps: 5,
                        sets: 0,
                    },
                )),
            ],
        }];
        let id = from(&mut app, "Sam", ops).unwrap();
        assert_eq!(answer(&mut app, &id, true).problem, "");
        let workout = app
            .view()
            .get_workout(GetWorkoutRequest {
                workout_id: started.id.clone(),
            })
            .unwrap();
        let squat = working(&workout.proposed_sets, "squat");
        assert!(squat.iter().all(|s| s.target_weight == 225.0));
        assert!(working(&workout.proposed_sets, "bench_press").is_empty());
    }

    /// Every workout change must record something; one that can't apply
    /// records nothing of them all.
    #[test]
    fn strict_workout_changes_are_all_or_none() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let before = app.account.clone();
        let logged = app.log.len();
        let refused = app.call().apply_workout_changes(vec![
            mutation(Mutation::AdjustExerciseWeight(
                AdjustExerciseWeightRequest {
                    workout_id: started.id.clone(),
                    exercise: "squat".into(),
                    working_weight: 225.0,
                    target_reps: 5,
                    sets: 0,
                },
            )),
            // No such workout.
            mutation(Mutation::RemoveExercise(RemoveExerciseRequest {
                workout_id: "none".into(),
                exercise: "squat".into(),
            })),
        ]);
        assert!(
            matches!(&refused, Err(CoreError::FailedPrecondition(m)) if m.starts_with("changes[1]")),
            "{refused:?}"
        );
        assert_eq!(app.log.len(), logged);
        assert_eq!(app.account, before);
        app.call()
            .apply_workout_changes(vec![mutation(Mutation::RemoveExercise(
                RemoveExerciseRequest {
                    workout_id: started.id.clone(),
                    exercise: "squat".into(),
                },
            ))])
            .unwrap();
        assert_eq!(app.log.len(), logged + 1);
    }

    #[test]
    fn a_change_says_what_it_does() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let mut program = renamed(&app, "Sam's plan");
        program.transition_seconds = 45;
        from(
            &mut app,
            "Sam",
            vec![
                by_hand("squat", 225.0, 5),
                ChangeOp::BodyWeight {
                    weight_kg: 80.0,
                    measured_at_ms: 0,
                },
                ChangeOp::SetProgram {
                    program: ProgramRef::new(program),
                    edits: Vec::new(),
                    note: String::new(),
                },
            ],
        )
        .unwrap();
        let shown = &app.view().changes()[0];
        assert_eq!(
            (
                shown.from_name.as_str(),
                shown.via.as_str(),
                shown.program_moved
            ),
            ("Sam", "Claude", false)
        );
        assert_eq!(shown.steps[0].lines, ["Squat: 225 lb × 5 next"]);
        assert_eq!(shown.steps[1].lines, ["Body weight: 176.4 lb"]);
        assert_eq!(shown.steps[1].measured_at_ms, NOW, "filled in when sent");
        let diff = shown.steps[2].diff.as_ref().unwrap();
        assert!(diff
            .numbers
            .iter()
            .any(|n| n.path == "transition_seconds" && n.after == 45.0));
        // The programme moved since: the app says so first.
        let program_json = renamed(&app, "Mine").to_json();
        app.call()
            .set_program(SetProgramRequest {
                program_json,
                ..Default::default()
            })
            .unwrap();
        assert!(app.view().changes()[0].program_moved);
    }

    /// Another account's programme, made this one's: its own lifts (by
    /// history or a hand-set weight) stay, a lift both have by another key
    /// is called by this account's, and workouts it has by name keep their
    /// ids.
    #[test]
    fn adopting_a_programme_keeps_what_is_the_accounts_own() {
        let mut target = App::new();
        onboard(&mut target, WeightUnit::Lb);
        let mut mine = (*target.account.program.0).clone();
        let squat = mine.exercise("squat").unwrap().clone();
        mine.exercises.push(schlift_core::program::ExerciseDef {
            key: "zercher_squat".into(),
            name: "Zercher Squat".into(),
            ..squat.clone()
        });
        mine.exercises.push(schlift_core::program::ExerciseDef {
            key: "belt_squat".into(),
            name: "Belt Squat".into(),
            ..squat.clone()
        });
        target
            .call()
            .set_program(SetProgramRequest {
                program_json: mine.to_json(),
                ..Default::default()
            })
            .unwrap();
        target
            .call()
            .set_override(SetOverrideRequest {
                exercise: "zercher_squat".into(),
                weight: 135.0,
                reps: 5,
                sets: None,
            })
            .unwrap();
        import_session(&mut target, "belt_squat", 200.0, 5, &[5, 5, 5], NOW - DAY);

        let mut source = App::new();
        onboard(&mut source, WeightUnit::Lb);
        let mut theirs = (*source.account.program.0).clone();
        theirs.name = "Theirs".into();
        // Belt squat, by another key.
        theirs.exercises.push(schlift_core::program::ExerciseDef {
            key: "belt_squat_machine".into(),
            name: "belt squat".into(),
            ..squat
        });
        theirs.workouts[0]
            .exercises
            .push("belt_squat_machine".into());
        let adopted = schlift_core::program::adopt(&theirs, &target.account);
        assert_eq!(adopted.name, "Theirs");
        assert!(adopted.knows("zercher_squat"), "a hand-set lift stays");
        assert!(adopted.knows("belt_squat"));
        assert!(
            !adopted.knows("belt_squat_machine"),
            "called by its key here"
        );
        assert!(adopted.workouts[0]
            .exercises
            .contains(&"belt_squat".to_string()));
        for w in &adopted.workouts {
            let here = target
                .account
                .program
                .workouts
                .iter()
                .find(|m| m.name == w.name)
                .unwrap();
            assert_eq!(w.id, here.id, "{} keeps its id", w.name);
        }
        let overrides = target.account.overrides.clone();
        let set = target
            .call()
            .record_program(adopted, "person:Sam", "")
            .unwrap();
        assert!(set.iter().all(|p| !p.error), "{set:?}");
        assert_eq!(target.account.overrides, overrides, "hand-set weights stay");
    }

    /// Made as edits, a programme change lands on the programme as it is
    /// when accepted: what the person changed meanwhile stays.
    #[test]
    fn edits_land_on_the_programme_as_it_is_by_then() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let arms = edited(
            &app,
            json!([{ "set": "workouts[arms]", "value": {
                "name": "Arms", "exercises": ["barbell_curl", "skull_crusher"] } }]),
        );
        let id = from(&mut app, "Sam", vec![arms]).unwrap();
        let gone = app.account.program.workouts[0].id.clone();
        app.call()
            .delete_template(DeleteTemplateRequest {
                template_id: gone.clone(),
            })
            .unwrap();
        let shown = &app.view().changes()[0];
        assert!(!shown.program_moved, "nothing of theirs is undone");
        let workouts = &shown.steps[0].diff.as_ref().unwrap().workouts;
        assert_eq!(
            workouts
                .iter()
                .map(|w| (w.verb, w.name.as_str()))
                .collect::<Vec<_>>(),
            [(ChangeVerb::Add as i32, "Arms")]
        );
        assert_eq!(answer(&mut app, &id, true).problem, "");
        assert!(app.account.program.workout("arms").is_some());
        assert!(app.account.program.workout(&gone).is_none());

        // One that no longer fits says so, in words, and records nothing.
        let first = app.account.program.workouts[0].id.clone();
        let rest = edited(
            &app,
            json!([{ "set": format!("workouts[{first}].rotation"), "value": false }]),
        );
        let id = from(&mut app, "Sam", vec![rest]).unwrap();
        app.call()
            .delete_template(DeleteTemplateRequest { template_id: first })
            .unwrap();
        assert_eq!(
            app.view().changes()[0].problem,
            "It doesn't fit your programme as it is now"
        );
        let logged = app.log.len();
        assert!(!answer(&mut app, &id, true).problem.is_empty());
        assert_eq!(app.log.len(), logged);
    }

    /// A longer rest for the whole programme is one number, not every lift
    /// listed again unchanged; a lift's own rest lists that lift.
    #[test]
    fn a_rest_for_every_lift_is_said_once() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let diff = |app: &mut App, who: &str, edits| {
            let op = edited(app, edits);
            let id = from(app, who, vec![op]).unwrap();
            let shown = app.view().changes().into_iter().find(|c| c.id == id);
            shown.unwrap().steps[0].diff.clone().unwrap()
        };
        let all = diff(
            &mut app,
            "Sam",
            json!([{ "set": "defaults.rest_seconds", "value": 150 }]),
        );
        assert!(
            all.lifts.is_empty(),
            "no lift's rule moved: {:?}",
            all.lifts
        );
        assert!(all
            .numbers
            .iter()
            .any(|n| n.path == "defaults.rest_seconds"));
        let one = diff(
            &mut app,
            "Alex",
            json!([{ "set": "exercises[squat].settings.rest_seconds", "value": 240 }]),
        );
        let lifts: Vec<_> = one.lifts.iter().map(|l| l.exercise.as_str()).collect();
        assert_eq!(lifts, ["squat"]);
    }

    /// Phases are said, a line each; a change the rest of the words leave out
    /// still says something moves.
    #[test]
    fn a_programme_change_says_its_phases() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let lines = |app: &mut App, edits: serde_json::Value, yes: bool| {
            let op = edited(app, edits);
            let id = from(app, "Sam", vec![op]).unwrap();
            let shown = app.view().changes().into_iter().find(|c| c.id == id);
            answer(app, &id, yes);
            shown.unwrap().steps[0].lines.clone()
        };
        let added = json!([
            { "set": "phases[strength]", "value": { "name": "Strength", "weeks": 3, "settings": { "sets": 5 } } },
            { "set": "phases[deload]", "value": { "name": "Deload", "weeks": 1, "scale": 0.6 } }
        ]);
        assert_eq!(
            lines(&mut app, added, true),
            [
                "Strength phase: 3 weeks, its own settings",
                "Deload phase: 1 week, weights at 60%"
            ]
        );
        assert_eq!(
            lines(&mut app, json!([{ "remove": "phases[deload]" }]), false),
            ["Deload phase: Removed"]
        );
        assert_eq!(
            lines(
                &mut app,
                json!([{ "set": "notes", "value": "Slower" }]),
                false
            ),
            ["Programme: Other details changed"]
        );
    }

    /// A lift's own sets and rest, while a phase that sets them runs, change
    /// no workout to come: it says so, and which phase.
    #[test]
    fn a_change_a_phase_wins_over_says_so() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let rest = |app: &App| {
            let lift = app.account.program.workouts[0].exercises[0].clone();
            json!([{ "set": format!("exercises[{lift}].settings.rest_seconds"), "value": 47 }])
        };
        let told = |app: &mut App, edits: serde_json::Value| {
            let op = edited(app, edits);
            let id = from(app, "Sam", vec![op]).unwrap();
            let shown = app.view().changes().into_iter().find(|c| c.id == id);
            let shown = shown.unwrap();
            answer(app, &id, false);
            (shown.nothing_new, shown.held_by_phase)
        };
        let edits = rest(&app);
        assert_eq!(told(&mut app, edits.clone()), (false, String::new()));
        let phased = schlift_core::program::edit::apply(
            &app.account.program,
            json!([{ "set": "phases", "value": [{ "id": "block", "name": "Strength block",
                "weeks": 4, "settings": { "rest_seconds": 120 } }] }])
            .as_array()
            .unwrap(),
        )
        .unwrap();
        app.call()
            .set_program(SetProgramRequest {
                program_json: phased.to_string(),
                ..Default::default()
            })
            .unwrap();
        assert_eq!(told(&mut app, edits), (true, "Strength block".into()));
        // The phase's own setting tells; so does how much a lift goes up by,
        // before any number moves.
        let phase = json!([{ "set": "phases[block].settings.rest_seconds", "value": 47 }]);
        assert!(!told(&mut app, phase).0);
        let note = json!([{ "set": "notes", "value": "Four weeks" }]);
        assert_eq!(told(&mut app, note), (true, String::new()));
    }

    /// The whole change laid out: the lift whose rule moves, before and
    /// after, and a new workout in the week.
    #[test]
    fn a_programme_change_is_laid_out() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        let op = edited(
            &app,
            json!([
                { "set": "exercises[squat].settings", "value": {
                    "sets": 3, "reps": 5, "progression": { "kind": "linear", "increment_lb": 5.0,
                    "deload_after_fails": 3, "deload_factor": 0.9 } } },
                { "set": "workouts[arms]", "value": {
                    "name": "Arms", "exercises": ["barbell_curl", "skull_crusher"] } }
            ]),
        );
        from(&mut app, "Sam", vec![op]).unwrap();
        let diff = app.view().changes()[0].steps[0].diff.clone().unwrap();
        let squat = diff.lifts.iter().find(|l| l.exercise == "squat").unwrap();
        assert_eq!(squat.after.as_ref().unwrap().kind, "linear");
        assert_ne!(squat.before.as_ref().unwrap().kind, "linear");
        assert!(diff
            .lifts
            .iter()
            .all(|l| l.exercise == "squat" || l.before.is_none()));
        assert!(diff.rotation_after.contains(&"Arms".to_string()));
        assert!(!diff.rotation_before.contains(&"Arms".to_string()));
    }

    /// Everything a person does mid-workout, sent instead: logged, undone,
    /// started, noted and ended, each in words, each done on a yes.
    #[test]
    fn a_whole_workout_goes_by_changes() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
        let started = start(&mut app, &["squat"]);
        let id = started.id.clone();
        let sets = working(&started.proposed_sets, "squat");
        let yes = |app: &mut App, m: Mutation| -> String {
            let change = from(app, "me", vec![to_workout(&id, m)]).unwrap();
            let line = app.view().changes()[0].steps[0].lines.join("; ");
            app.now_ms += 30_000;
            assert_eq!(answer(app, &change, true).problem, "", "{line}");
            line
        };
        let log = |set: &ProposedSet| {
            Mutation::CompleteSet(CompleteSetRequest {
                workout_id: id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: 5,
                actual_weight: 200.0,
                completed_at_ms: 0,
            })
        };
        let start_set = Mutation::StartSet(StartSetRequest {
            workout_id: id.clone(),
            proposed_set_id: sets[0].id.clone(),
            started_at_ms: 0,
        });
        assert_eq!(yes(&mut app, start_set), "Squat set 1: Start now");
        let lifting = app.account.active_workout().unwrap().workout.clone();
        assert_eq!(lifting.lifting_started_at_ms, app.now_ms, "as they say yes");
        let sent = app.now_ms;
        assert_eq!(
            yes(&mut app, log(&sets[0])),
            "Squat set 1: Done, 200 lb × 5"
        );
        let done = app.account.active_workout().unwrap().completed_sets[0].clone();
        assert_eq!(done.ended_at_ms, sent, "done when it was logged");
        let undo = Mutation::DeleteCompletedSet(DeleteCompletedSetRequest {
            workout_id: id.clone(),
            completed_set_id: done.id,
        });
        assert_eq!(yes(&mut app, undo), "Squat set 1: Not done");
        let note = Mutation::WriteNote(WriteWorkoutNoteRequest {
            workout_id: id.clone(),
            text: "Deeper".into(),
            ..Default::default()
        });
        assert_eq!(yes(&mut app, note), "Note: Deeper");
        // An end sent before a set done since ends after it.
        let end = Mutation::EndWorkout(EndWorkoutRequest {
            workout_id: id.clone(),
            ended_at_ms: 0,
            rating: None,
        });
        let change = from(&mut app, "me", vec![to_workout(&id, end)]).unwrap();
        app.now_ms += 60_000;
        let last = app.now_ms;
        batch(&mut app, vec![mutation(log(&sets[0]))]);
        app.now_ms += 60_000;
        assert_eq!(answer(&mut app, &change, true).problem, "");
        let ended = app.account.workout(&id).unwrap().workout.ended_at_ms;
        assert_eq!(ended, last);
        assert!(app.account.active_workout().is_none());
    }

    /// A change whose moment has passed says so, changes nothing, and never
    /// lands on another set.
    #[test]
    fn a_change_too_late_says_so() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "squat", 200.0, 5, &[5, 5, 5], NOW - DAY);
        let started = start(&mut app, &["squat", "bench_press"]);
        let id = started.id.clone();
        let squat = working(&started.proposed_sets, "squat");
        let done = |set: &ProposedSet, reps: i32| {
            Mutation::CompleteSet(CompleteSetRequest {
                workout_id: id.clone(),
                proposed_set_id: set.id.clone(),
                actual_reps: reps,
                actual_weight: 200.0,
                completed_at_ms: 0,
            })
        };
        let plan = |set: &ProposedSet, f: &dyn Fn(&mut SetPlan)| {
            let mut plan = SetPlan {
                proposed_set_id: set.id.clone(),
                ..Default::default()
            };
            f(&mut plan);
            Mutation::PlanSets(PlanSetsRequest {
                workout_id: id.clone(),
                sets: vec![plan],
            })
        };
        let heavier = Mutation::AdjustExerciseWeight(AdjustExerciseWeightRequest {
            workout_id: id.clone(),
            exercise: "squat".into(),
            working_weight: 225.0,
            target_reps: 5,
            sets: 0,
        });
        let send = |app: &mut App, m: Mutation| from(app, "me", vec![to_workout(&id, m)]).unwrap();
        let problem = |app: &App, change: &str| {
            let changes = app.view().changes();
            let c = changes.iter().find(|c| c.id == change).unwrap();
            assert_eq!(c.lapsed, !c.problem.is_empty());
            c.problem.clone()
        };
        let logged = send(&mut app, done(&squat[0], 3));
        let lighter = send(
            &mut app,
            plan(&squat[0], &|p| p.target_weight = Some(185.0)),
        );
        batch(&mut app, vec![mutation(done(&squat[0], 5))]);
        assert_eq!(problem(&app, &logged), "Squat set 1 is already done");
        assert_eq!(problem(&app, &lighter), "Squat set 1 is already done");
        let before = app.account.active_workout().unwrap().clone();
        assert!(!answer(&mut app, &logged, true).problem.is_empty());
        assert_eq!(app.account.active_workout().unwrap(), &before);

        // The rest running now, once the next set is done.
        let rest = send(&mut app, plan(&squat[0], &|p| p.rest_seconds = Some(60)));
        assert_eq!(problem(&app, &rest), "");
        app.now_ms += 60_000;
        batch(&mut app, vec![mutation(done(&squat[1], 5))]);
        assert_eq!(problem(&app, &rest), "That rest is over");

        let adjust = send(&mut app, heavier);
        app.now_ms += 60_000;
        for set in &squat[2..] {
            batch(&mut app, vec![mutation(done(set, 5))]);
        }
        assert_eq!(problem(&app, &adjust), "Squat is already done");
        let undone = app.account.active_workout().unwrap().completed_sets[0]
            .id
            .clone();
        let undo = Mutation::DeleteCompletedSet(DeleteCompletedSetRequest {
            workout_id: id.clone(),
            completed_set_id: undone,
        });
        let again = send(&mut app, undo.clone());
        batch(&mut app, vec![mutation(undo)]);
        assert_eq!(problem(&app, &again), "That set isn't done any more");
        let bench = send(
            &mut app,
            Mutation::RemoveExercise(RemoveExerciseRequest {
                workout_id: id.clone(),
                exercise: "bench_press".into(),
            }),
        );
        assert_eq!(answer(&mut app, &bench, true).problem, "");
    }

    /// The workout under way thrown away on a yes is that workout's own
    /// event, which who they train with hears.
    #[test]
    fn the_workout_under_way_is_thrown_away_on_a_yes() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let op = ChangeOp::Discard {
            workout_id: started.id.clone(),
        };
        let id = from(&mut app, "me", vec![op]).unwrap();
        let logged = app.log.len();
        assert_eq!(answer(&mut app, &id, true).problem, "");
        assert_eq!(
            kinds_since(&app, logged),
            ["ChangeAnswered", "WorkoutDiscarded"]
        );
        assert!(app.account.workouts.is_empty());
        assert!(app.account.active_workout().is_none());
    }

    /// An import's lift sorted on a yes: into another lift, its history
    /// with it, carried by the answer; or one of its own, its muscles put
    /// right. Sorted meanwhile, it says so.
    #[test]
    fn a_lift_is_sorted_on_a_yes() {
        let sort = |exercise: &str, into: &str| ChangeOp::SortLift {
            exercise: exercise.into(),
            into: into.into(),
            weights: Default::default(),
            equipment: String::new(),
        };
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let mut mine = (*app.account.program.0).clone();
        for (key, name) in [("shrug_x", "Shrugs (Strong)"), ("sled", "Sled")] {
            let like = mine.exercise("barbell_row").unwrap().clone();
            mine.exercises.push(schlift_core::program::ExerciseDef {
                key: key.into(),
                name: name.into(),
                unsorted: true,
                also_called: Vec::new(),
                ..like
            });
        }
        app.call()
            .set_program(SetProgramRequest {
                program_json: mine.to_json(),
                ..Default::default()
            })
            .unwrap();
        // Many workouts: each is thrown away and imported again.
        for day in 1..=40 {
            import_session(&mut app, "shrug_x", 135.0, 5, &[5, 5], NOW - day * DAY);
        }
        let id = from(&mut app, "me", vec![sort("shrug_x", "barbell_row")]).unwrap();
        let late = from(&mut app, "Sam", vec![sort("shrug_x", "")]).unwrap();
        let line = &app.view().changes()[0].steps[0].lines[0];
        assert!(
            line.starts_with("Shrugs (Strong): The same lift as "),
            "{line}"
        );
        assert_eq!(answer(&mut app, &id, true).problem, "");
        assert!(app.account.program.exercise("shrug_x").is_none());
        assert_eq!(app.account.workouts.len(), 40);
        assert!(app
            .account
            .workouts
            .iter()
            .all(|w| w.proposed_sets.iter().all(|s| s.exercise == "barbell_row")));
        let answered = app.log.last().unwrap();
        assert!(answered.plans_are_sane(), "the server takes it");
        let waiting = &app.view().changes()[0];
        assert_eq!(waiting.id, late);
        assert_eq!(waiting.problem, "The lift it sorts is sorted already");

        let own = ChangeOp::SortLift {
            exercise: "sled".into(),
            into: String::new(),
            weights: [("quads".to_string(), 1.0)].into(),
            equipment: "machine".into(),
        };
        let id = from(&mut app, "me", vec![own]).unwrap();
        assert_eq!(answer(&mut app, &id, true).problem, "");
        let sled = app.account.program.exercise("sled").unwrap();
        assert!(!sled.unsorted);
        assert_eq!(sled.weights.len(), 1);
        assert_eq!(app.account.programs.last().unwrap().author, "person:me");
    }

    #[test]
    fn changes_survive_a_snapshot() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let a = from(&mut app, "Sam", vec![by_hand("squat", 100.0, 5)]).unwrap();
        let b = from(&mut app, "Sam", vec![by_hand("bench_press", 100.0, 5)]).unwrap();
        from(&mut app, "Alex", vec![by_hand("squat", 110.0, 5)]).unwrap();
        from(&mut app, "Kim", vec![by_hand("squat", 120.0, 5)]).unwrap();
        answer(&mut app, &a, true);
        answer(&mut app, &b, false);
        app.call().withdraw_changes("person:Alex").unwrap();
        let written = schlift_core::snapshot::snapshot(&app.account, 7);
        let (restored, seq) = schlift_core::snapshot::restore(&written).unwrap();
        assert_eq!(seq, 7);
        assert_eq!(restored, app.account);
        assert_eq!(restored.changes.len(), 4);
    }
}

/// The Time page's three numbers: what the workout was planned to take,
/// what is left of it, and the two together with the time so far.
mod time_left {
    use super::*;

    fn state(app: &App, id: &str) -> GetWorkoutResponse {
        app.view()
            .get_workout(GetWorkoutRequest {
                workout_id: id.to_string(),
            })
            .unwrap()
    }

    fn left(state: &GetWorkoutResponse) -> WorkoutLeft {
        state.left.expect("a workout under way has time left")
    }

    /// Squat and bench done before, so neither starts on a ramp.
    fn started(app: &mut App) -> StartWorkoutResponse {
        onboard(app, WeightUnit::Lb);
        import_session(app, "squat", 185.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        import_session(app, "bench_press", 135.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        start(app, &["squat", "bench_press"])
    }

    /// Fresh, what is left is what it was planned to take: its lifts'
    /// estimates summed, kept on the workout.
    #[test]
    fn a_fresh_workout_has_its_plan_left() {
        let mut app = App::new();
        let started = started(&mut app);
        let planned: i32 = started
            .exercise_logs
            .iter()
            .map(|l| l.decision.as_ref().unwrap().estimated_seconds)
            .sum();
        assert!(planned > 0);
        let state = state(&app, &started.id);
        assert_eq!(state.workout.as_ref().unwrap().planned_seconds, planned);
        let left = left(&state);
        // Each lift's estimate is whole seconds, rounded down.
        assert!(
            (left.seconds - planned).abs() <= 2,
            "{} left of {planned}",
            left.seconds
        );
        assert_eq!(left.gap_seconds, 0);
        assert_eq!(left.last_ended_at_ms, 0);
    }

    /// A lift never done starts on its ramp, its working sets not laid
    /// out yet: what is left still counts the sets it was planned.
    #[test]
    fn a_ramp_counts_the_sets_it_will_lead_to() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        let started = start(&mut app, &["squat"]);
        let planned = started.workout.as_ref().unwrap().planned_seconds;
        assert!(planned > 0);
        let left = left(&state(&app, &started.id)).seconds;
        assert!((left - planned).abs() <= 1, "{left} left of {planned}");
    }

    /// Each set done takes its share off what is left, and the rest after
    /// it is the gap before the next; the plan stays as it was.
    #[test]
    fn sets_done_shrink_what_is_left() {
        let mut app = App::new();
        let started = started(&mut app);
        let fresh = left(&state(&app, &started.id)).seconds;
        let squat = working(&started.proposed_sets, "squat");
        let done = NOW + 600_000;
        batch(
            &mut app,
            vec![complete_set(&squat[0], 5, squat[0].target_weight, done)],
        );
        let after = state(&app, &started.id);
        let one = left(&after);
        assert!(one.seconds < fresh, "{} then {fresh}", one.seconds);
        assert_eq!(one.last_ended_at_ms, done);
        assert!(one.gap_seconds > 0, "the rest before the next squat");
        batch(
            &mut app,
            vec![complete_set(
                &squat[1],
                5,
                squat[1].target_weight,
                done + 200_000,
            )],
        );
        let two = left(&state(&app, &started.id));
        assert!(two.seconds < one.seconds);
        assert_eq!(
            after.workout.unwrap().planned_seconds,
            state(&app, &started.id).workout.unwrap().planned_seconds
        );
    }

    /// A lift added grows what is left by about its own estimate; the
    /// plan stays what it was at the start.
    #[test]
    fn a_lift_added_grows_what_is_left() {
        let mut app = App::new();
        let started = started(&mut app);
        let before = state(&app, &started.id);
        let added = batch(
            &mut app,
            vec![mutation(Mutation::AddExercises(AddExercisesRequest {
                workout_id: started.id.clone(),
                exercises: vec!["barbell_row".to_string()],
            }))],
        )
        .workout_state
        .unwrap();
        assert!(left(&added).seconds > left(&before).seconds);
        assert_eq!(
            added.workout.as_ref().unwrap().planned_seconds,
            before.workout.as_ref().unwrap().planned_seconds
        );
    }

    fn set_program(app: &mut App, program: &schlift_core::program::Program) {
        let set = app
            .call()
            .set_program(SetProgramRequest {
                program_json: program.to_json(),
                note: "time left".into(),
                author: "test".into(),
                ..Default::default()
            })
            .unwrap();
        assert!(set.problems.iter().all(|p| !p.error), "{:?}", set.problems);
    }

    fn program(app: &App) -> schlift_core::program::Program {
        (*app.account.program).clone()
    }

    fn planned_of(started: &StartWorkoutResponse) -> i32 {
        started.workout.as_ref().unwrap().planned_seconds
    }

    /// Drops and myo-rep minis, fresh: what is left is the plan, the rest
    /// after each lift's last set (its last drop or mini) left out of both.
    #[test]
    fn drops_and_minis_left_fresh_are_the_plan() {
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "bench_press", 150.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        import_session(
            &mut app,
            "lateral_raise",
            20.0,
            10,
            &[10, 10, 10],
            NOW - 2 * DAY,
        );
        let mut p = program(&app);
        for e in p.exercises.iter_mut() {
            match e.key.as_str() {
                "bench_press" => e.settings.scheme = Some("drop_finish".into()),
                "lateral_raise" => e.settings.scheme = Some("myo".into()),
                _ => {}
            }
        }
        set_program(&mut app, &p);
        for lifts in [
            &["bench_press"][..],
            &["lateral_raise"],
            &["bench_press", "lateral_raise"],
        ] {
            let started = start(&mut app, lifts);
            assert!(
                started
                    .proposed_sets
                    .iter()
                    .any(|s| s.role == SetRole::Drop as i32 || s.role == SetRole::Mini as i32),
                "{lifts:?} has drops or minis"
            );
            let planned = planned_of(&started);
            let left = left(&state(&app, &started.id)).seconds;
            assert!(
                (left - planned).abs() <= lifts.len() as i32,
                "{lifts:?}: {left} left of {planned}"
            );
            end(&mut app, &started.id, NOW + 60_000);
        }
    }

    /// A superset: after a set of the first lift the gap is the round's
    /// short move to the second, not the move between two lifts, and the
    /// second lift is no move away either.
    #[test]
    fn a_superset_rests_its_rounds() {
        use schlift_core::program::{GroupDef, WorkoutDef};
        let mut app = App::new();
        onboard(&mut app, WeightUnit::Lb);
        import_session(&mut app, "bench_press", 150.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        import_session(&mut app, "barbell_row", 135.0, 5, &[5, 5, 5], NOW - 2 * DAY);
        let mut p = program(&app);
        p.workouts.push(WorkoutDef {
            id: "ss".into(),
            name: "Superset".into(),
            exercises: vec!["bench_press".into(), "barbell_row".into()],
            rotation: true,
            notes: String::new(),
            groups: vec![GroupDef {
                exercises: vec!["bench_press".into(), "barbell_row".into()],
                rest_seconds: Some(90),
            }],
            lifts: Default::default(),
        });
        let transition = p.transition_seconds;
        let between = p.costs.between_seconds;
        set_program(&mut app, &p);
        let started = app
            .call()
            .start_workout(StartWorkoutRequest {
                template_id: "ss".into(),
                ..Default::default()
            })
            .unwrap();
        let fresh = left(&state(&app, &started.id)).seconds;
        // Each lift's sets and the rounds' rests between them: no move to
        // the second lift on top.
        let bench = working(&started.proposed_sets, "bench_press");
        let row = working(&started.proposed_sets, "barbell_row");
        assert!(bench.iter().all(|s| s.rest_seconds == transition));
        let set = app.account.program.costs.set_seconds;
        let rests: i32 = bench[..bench.len() - 1]
            .iter()
            .chain(&row[..row.len() - 1])
            .map(|s| s.rest_seconds)
            .sum();
        let lifts_and_rests = (bench.len() + row.len()) as f32 * set + rests as f32;
        let warmed = ["bench_press", "barbell_row"]
            .iter()
            .filter(|ex| {
                started
                    .proposed_sets
                    .iter()
                    .any(|s| s.exercise == **ex && s.warmup)
            })
            .count() as f32;
        let expected = lifts_and_rests + warmed * app.account.program.costs.warmup_seconds;
        assert!(
            (fresh as f32 - expected).abs() <= 1.0,
            "{fresh} left, {expected} without a move ({between}) to the row"
        );
        batch(
            &mut app,
            vec![complete_set(
                &bench[0],
                5,
                bench[0].target_weight,
                NOW + 600_000,
            )],
        );
        let after = left(&state(&app, &started.id));
        assert_eq!(after.gap_seconds, transition, "the round's move to the row");
        assert!(after.seconds < fresh);
    }

    /// A rest changed mid-workout counts as changed: what is left reads
    /// each set's own rest, not the one the lift was planned with.
    #[test]
    fn a_rest_changed_mid_workout_counts() {
        let mut app = App::new();
        let started = started(&mut app);
        let before = left(&state(&app, &started.id)).seconds;
        let squat = working(&started.proposed_sets, "squat");
        let longer: Vec<SetPlan> = squat
            .iter()
            .map(|s| SetPlan {
                proposed_set_id: s.id.clone(),
                rest_seconds: Some(s.rest_seconds + 60),
                ..Default::default()
            })
            .collect();
        batch(
            &mut app,
            vec![mutation(Mutation::PlanSets(PlanSetsRequest {
                workout_id: started.id.clone(),
                sets: longer,
            }))],
        );
        let after = left(&state(&app, &started.id)).seconds;
        // A minute more after each squat but the last.
        assert_eq!(after - before, 60 * (squat.len() as i32 - 1));
    }

    /// The program's costs changed mid-workout leave it as it was planned:
    /// fresh, what is left is still the plan.
    #[test]
    fn a_program_changed_mid_workout_leaves_the_plan() {
        let mut app = App::new();
        let started = started(&mut app);
        let planned = planned_of(&started);
        let mut p = program(&app);
        p.costs.set_seconds *= 3.0;
        p.costs.between_seconds *= 3.0;
        app.now_ms += 60_000;
        set_program(&mut app, &p);
        let left = left(&state(&app, &started.id)).seconds;
        assert!((left - planned).abs() <= 2, "{left} left of {planned}");
    }

    /// Ended, nothing is left to count.
    #[test]
    fn an_ended_workout_has_none_left() {
        let mut app = App::new();
        let started = started(&mut app);
        end(&mut app, &started.id, NOW + 3_600_000);
        assert!(state(&app, &started.id).left.is_none());
    }
}
