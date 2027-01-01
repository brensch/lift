use super::*;
use crate::account::Account;
use crate::api::Call;
use crate::gym_stats::week_met;
use crate::pb::ApplyLibraryPlanRequest;
use crate::program::before;
use crate::volume::normal_week;

fn sets(of: &[(&str, f32)]) -> BTreeMap<String, f32> {
    of.iter().map(|(m, n)| (m.to_string(), *n)).collect()
}

/// What `n` sets of a built-in exercise give each muscle.
fn sets_of(exercise: &str, n: f32) -> BTreeMap<String, f32> {
    let trains = &catalogue::exercise(exercise).unwrap().trains;
    trains
        .iter()
        .map(|(m, part)| (m.clone(), part * n))
        .collect()
}

fn percent(group: &str, sets: &BTreeMap<String, f32>) -> i32 {
    let group = standard(group).unwrap();
    (group.completion(&Program::builtin(), sets) * 100.0).round() as i32
}

/// The examples `docs/architecture/muscles.md` works through.
#[test]
fn completion_goes_by_size() {
    // Ten sets of rows and pulldowns' muscles, and none of the rest: a big
    // muscle left out holds the group back more than a small one.
    let rotation = percent("back", &sets_of("cable_external_rotation", 10.0));
    assert!((15..30).contains(&rotation), "{rotation}: not a back day");
    let seated = percent("calves", &sets_of("seated_calf_raise", 10.0));
    let standing = percent("calves", &sets_of("calf_raise", 10.0));
    assert!(seated < 75 && standing > 90, "{seated} {standing}");
    // More than a muscle's week makes up for no other.
    let ten = sets(&[("soleus", 10.0)]);
    let forty = sets(&[("soleus", 40.0)]);
    assert_eq!(percent("calves", &ten), percent("calves", &forty));
}

#[test]
fn a_set_counts_for_a_group_what_its_muscle_gets_most() {
    let back = standard("back").unwrap();
    let row = &catalogue::exercise("barbell_row").unwrap().trains;
    assert_eq!(back.credit(row), 1.0);
    let nothing = sets(&[("soleus", 1.0)]);
    assert_eq!(back.credit(&nothing), 0.0);
}

/// Two groups that hold a muscle don't make it worth twice.
#[test]
fn a_shared_muscle_is_worth_one_group() {
    let program = Program::builtin();
    let one = MuscleGroups(vec![standard("calves").unwrap().clone()]);
    let mut twice = one.clone();
    twice.0.push(MuscleGroup {
        id: "my_lower_leg".into(),
        ..twice.0[0].clone()
    });
    let (none, gives) = (BTreeMap::new(), sets_of("calf_raise", 3.0));
    let once = one.worth(&program, &none, &gives);
    assert!(once > 0.0);
    assert_eq!(once, twice.worth(&program, &none, &gives));
    // In a smaller group too, it's worth what it is there.
    twice.0[1].muscles = vec!["soleus".into()];
    assert!(twice.worth(&program, &none, &gives) > once);
    // A week done is worth no more.
    let done = sets_of("calf_raise", 20.0);
    assert_eq!(twice.worth(&program, &done, &gives), 0.0);
}

/// A group is rested once half of it, by size, is.
#[test]
fn a_group_rests_by_size() {
    let calves = standard("calves").unwrap();
    let at =
        |soleus: i64, rest: i64| calves.rested_at(|m| if m == "soleus" { soleus } else { rest });
    assert_eq!(at(50, 90), 50, "the soleus is over half of it");
    assert_eq!(at(90, 50), 90);
}

/// No group of the person's own can be called what one of the app's is, or
/// a muscle, now or later.
#[test]
fn ids_of_groups_and_muscles_are_apart() {
    let groups = catalogue::standard_groups().iter().map(|g| &g.id);
    for id in groups.chain(catalogue::muscles().iter().map(|m| &m.id)) {
        assert!(!id.starts_with(OWN_GROUP), "{id}");
    }
}

/// A normal week of each ready-made plan, group by group: full or not as it
/// was counted before (sets against the target's low end), and as it is.
/// Kept beside the tests so a change to an exercise shows what it does.
#[test]
fn a_normal_week_of_each_plan() {
    const KEPT: &str = include_str!("../../tests/testdata/plan_weeks.txt");
    let mut out = String::from("plan, workouts a week, group: before, now\n");
    let plans = [
        ("stronglifts", 3.0),
        ("upper_lower", 4.0),
        ("push_pull_legs", 3.0),
        ("push_pull_legs", 6.0),
        ("full_body", 3.0),
    ];
    for (plan, a_week) in plans {
        let mut account = Account {
            program: Program::builtin_before(),
            ..Account::default()
        };
        let mut call = Call::new(&mut account, 1_800_000_000_000, "plan");
        call.apply_library_plan(ApplyLibraryPlanRequest {
            plan_id: plan.into(),
        })
        .unwrap();
        let rules = account.programs.last().map(|v| (*v.program).clone());
        let rules = rules.unwrap_or_else(|| (*Program::builtin_before()).clone());
        let old = rules.with_workouts(account.program.workouts.clone());
        let small = before::converted(&old, &old).program;
        let (was, now) = (normal_week(&old, a_week), normal_week(&small, a_week));
        for group in standard_groups().iter().filter(|g| g.on_home) {
            let key = if old.muscle(&group.id).is_some() {
                group.id.as_str()
            } else {
                "shoulders"
            };
            let low = old.volume.target_low;
            let before = complete(was.get(key).copied().unwrap_or(0.0), low);
            let after = group.completion(&small, &now);
            let changed = match (before >= 1.0, week_met(after)) {
                (true, false) => ", met before only",
                (false, true) => ", met now only",
                _ => "",
            };
            out.push_str(&format!(
                "{plan} {a_week}, {}: {}, {}{changed}\n",
                group.id,
                percent_done(before),
                percent_done(after)
            ));
        }
    }
    if std::env::var_os("UPDATE_CATALOGUE").is_some() {
        let path = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/testdata/plan_weeks.txt");
        std::fs::write(path, &out).unwrap();
        return;
    }
    assert_eq!(out, KEPT, "UPDATE_CATALOGUE=1 writes plan_weeks.txt again");
}

/// Every muscle an exercise works has one of the app's groups, and only one;
/// the rest are those no exercise works.
#[test]
fn every_muscle_trained_is_in_one_group() {
    const TRAINED_BY_NONE: [&str; 4] = [
        "intercostals",
        "serratus_posterior_inferior",
        "popliteus",
        "pelvic_floor",
    ];
    let all = Program::builtin_small();
    for muscle in catalogue::muscles() {
        let groups = standard_groups().iter().filter(|g| g.holds(&muscle.id));
        let trained = all.all_exercises().into_iter();
        let trained = trained
            .filter(|e| e.trains.get(&muscle.id).is_some_and(|n| *n > 0.0))
            .count();
        let none = TRAINED_BY_NONE.contains(&muscle.id.as_str());
        assert_eq!(groups.count(), usize::from(!none), "{}", muscle.id);
        assert_eq!(trained == 0, none, "{}: {trained} exercises", muscle.id);
    }
    for id in FEW_LIFTS {
        assert!(!standard(id).unwrap().on_home, "{id}");
    }
}

/// A group of someone's own called what one of the app's is: theirs keeps
/// its muscles and its place, and they can go on changing things; no other
/// takes the name.
#[test]
fn a_group_of_their_own_keeps_its_name_beside_the_apps() {
    let mut old = (*Program::builtin_before()).clone();
    let mut neck = old.muscles[0].clone();
    neck.key = "neck".into();
    neck.name = "Neck".into();
    neck.short_name = "Neck".into();
    neck.tracked = true;
    old.muscles.push(neck);
    let groups = before::converted(&old, &old).groups;
    let (theirs, apps) = (groups.get("my_neck").unwrap(), groups.get("neck").unwrap());
    assert!(theirs.on_home && !apps.on_home);
    assert!(theirs.holds("levator_scapulae"), "as it was read before");
    assert_eq!(Some(apps), standard("neck"));
    for id in FEW_LIFTS {
        assert!(!groups.get(id).unwrap().on_home, "{id}");
    }

    let mut next = groups.clone();
    next.order(&["neck".into()]);
    assert_eq!(next.problems_since(&groups), []);
    next.0.iter_mut().find(|g| g.id == "back").unwrap().name = "neck".into();
    assert_eq!(next.problems_since(&groups), []);
    next.0.iter_mut().find(|g| g.id == "back").unwrap().name = "Chest".into();
    assert_eq!(next.problems_since(&groups).len(), 1);
}
