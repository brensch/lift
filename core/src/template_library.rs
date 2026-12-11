//! The template library: templates/library.yaml, embedded at build time —
//! workouts anyone can copy into their program, and ready-made rotations
//! (`plans`) of them. A copy is the user's own: nothing follows the
//! library. Exercises are the built-in program's keys; the file is
//! validated by `cargo test`.

use crate::pb::{LibraryPlan, LibraryTemplate};
use crate::program::{Program, Progression};
use serde::Deserialize;
use std::collections::{BTreeMap, HashSet};
use std::sync::OnceLock;

const SOURCE: &str = include_str!("../../templates/library.yaml");

#[derive(Deserialize)]
struct File {
    groups: Vec<Group>,
    templates: Vec<Entry>,
    #[serde(default)]
    plans: Vec<Plan>,
}

#[derive(Deserialize)]
struct Plan {
    id: String,
    name: String,
    #[serde(default)]
    blurb: String,
    templates: Vec<String>,
    #[serde(default)]
    rules: Option<PlanRules>,
}

/// How a plan's lifts progress, as the plan is written (StrongLifts' 5×5):
/// rules by name, and the lift that follows each. Taking the plan (setup,
/// or making it the rotation) puts them in the program.
#[derive(Deserialize, Clone, Debug, PartialEq)]
pub struct PlanRules {
    pub progressions: BTreeMap<String, Progression>,
    pub lifts: BTreeMap<String, String>,
}

impl PlanRules {
    /// `program` with these rules, or None when it has them already.
    pub fn applied(&self, program: &Program) -> Option<Program> {
        let mut out = program.clone();
        for (name, rule) in &self.progressions {
            out.progressions.insert(name.clone(), rule.clone());
        }
        for (lift, rule) in &self.lifts {
            if let Some(e) = out.exercises.iter_mut().find(|e| &e.key == lift) {
                e.progression = Some(rule.clone());
            }
        }
        (out != *program).then_some(out)
    }
}

#[derive(Deserialize)]
struct Group {
    key: String,
    label: String,
}

#[derive(Deserialize)]
struct Entry {
    id: String,
    name: String,
    group: String,
    #[serde(default)]
    blurb: String,
    #[serde(default)]
    default: bool,
    exercises: Vec<String>,
}

/// Parses and validates the embedded file. An error names the entry.
pub fn load() -> Result<Vec<LibraryTemplate>, String> {
    parse(SOURCE).map(|(templates, _, _)| templates)
}

/// The embedded file's ready-made plans, validated against its templates.
pub fn load_plans() -> Result<Vec<LibraryPlan>, String> {
    parse(SOURCE).map(|(_, plans, _)| plans)
}

fn snake_case(id: &str) -> bool {
    !id.is_empty()
        && id
            .chars()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '_')
}

type Parsed = (
    Vec<LibraryTemplate>,
    Vec<LibraryPlan>,
    BTreeMap<String, PlanRules>,
);

fn parse(text: &str) -> Result<Parsed, String> {
    let file: File =
        serde_yaml::from_str(text).map_err(|e| format!("templates/library.yaml: {e}"))?;
    let mut seen = HashSet::new();
    let mut names = HashSet::new();
    let mut out = Vec::with_capacity(file.templates.len());
    for entry in file.templates {
        let id = entry.id.trim();
        if !snake_case(id) {
            return Err(format!("template id {id:?} must be lower_snake_case"));
        }
        if !seen.insert(id.to_string()) {
            return Err(format!("template id {id:?} appears twice"));
        }
        if entry.name.trim().is_empty() {
            return Err(format!("template {id}: empty name"));
        }
        // A workout is the entry of its name: the user has an entry when
        // they have a workout called that.
        if !names.insert(crate::program::name_key(&entry.name)) {
            return Err(format!(
                "template {id}: another entry is called {:?}",
                entry.name
            ));
        }
        let group = file
            .groups
            .iter()
            .find(|g| g.key == entry.group)
            .ok_or_else(|| format!("template {id}: unknown group {:?}", entry.group))?;
        if entry.exercises.is_empty() {
            return Err(format!("template {id}: no exercises"));
        }
        let builtin = Program::builtin();
        let mut exercises: Vec<String> = Vec::with_capacity(entry.exercises.len());
        for name in &entry.exercises {
            if !builtin.knows(name) {
                return Err(format!("template {id}: unknown exercise {name:?}"));
            }
            if exercises.contains(name) {
                return Err(format!("template {id}: exercise {name:?} listed twice"));
            }
            exercises.push(name.clone());
        }
        out.push(LibraryTemplate {
            id: id.to_string(),
            name: entry.name.trim().to_string(),
            blurb: entry.blurb.trim().to_string(),
            group_label: group.label.clone(),
            exercises,
            is_default: entry.default,
        });
    }
    if out.is_empty() {
        return Err("templates/library.yaml has no templates".into());
    }
    if !out.iter().any(|t| t.is_default) {
        return Err("templates/library.yaml marks nothing default: true".into());
    }
    let rules = plan_rules_of(&file.plans)?;
    let plans = parse_plans(file.plans, &out)?;
    Ok((out, plans, rules))
}

/// Each plan's rules, checked: every lift the built-in program's, every
/// rule one the plan names, and the built-in program with them valid.
fn plan_rules_of(plans: &[Plan]) -> Result<BTreeMap<String, PlanRules>, String> {
    let mut out = BTreeMap::new();
    for plan in plans {
        let Some(rules) = &plan.rules else {
            continue;
        };
        let id = plan.id.trim();
        for (lift, rule) in &rules.lifts {
            if !Program::builtin().knows(lift) {
                return Err(format!("plan {id}: unknown exercise {lift:?}"));
            }
            if !rules.progressions.contains_key(rule) {
                return Err(format!(
                    "plan {id}: {lift} follows {rule:?}, which it doesn't name"
                ));
            }
        }
        if let Some(program) = rules.applied(&Program::builtin()) {
            if let Some(p) = crate::program::check(&program).iter().find(|p| p.error) {
                return Err(format!("plan {id}: {}: {}", p.path, p.message));
            }
        }
        out.insert(id.to_string(), rules.clone());
    }
    Ok(out)
}

/// Each plan: a lower_snake_case id of its own, a name, and one or more
/// distinct ids of [templates].
fn parse_plans(
    plans: Vec<Plan>,
    templates: &[LibraryTemplate],
) -> Result<Vec<LibraryPlan>, String> {
    let mut seen = HashSet::new();
    let mut out = Vec::with_capacity(plans.len());
    for plan in plans {
        let id = plan.id.trim();
        if !snake_case(id) {
            return Err(format!("plan id {id:?} must be lower_snake_case"));
        }
        if !seen.insert(id.to_string()) {
            return Err(format!("plan id {id:?} appears twice"));
        }
        if plan.name.trim().is_empty() {
            return Err(format!("plan {id}: empty name"));
        }
        if plan.templates.is_empty() {
            return Err(format!("plan {id}: no templates"));
        }
        let mut library_ids: Vec<String> = Vec::with_capacity(plan.templates.len());
        for template in &plan.templates {
            let template = template.trim();
            if !templates.iter().any(|t| t.id == template) {
                return Err(format!("plan {id}: unknown template {template:?}"));
            }
            if library_ids.iter().any(|t| t == template) {
                return Err(format!("plan {id}: template {template:?} listed twice"));
            }
            library_ids.push(template.to_string());
        }
        out.push(LibraryPlan {
            id: id.to_string(),
            name: plan.name.trim().to_string(),
            blurb: plan.blurb.trim().to_string(),
            library_ids,
        });
    }
    Ok(out)
}

/// The validated library, in file order. `cargo test` validates the
/// embedded file (`embedded_library_is_valid`), so this never fails in a
/// build that passed its tests.
pub fn library() -> &'static [LibraryTemplate] {
    static LIBRARY: OnceLock<Vec<LibraryTemplate>> = OnceLock::new();
    LIBRARY.get_or_init(|| load().expect("templates/library.yaml is validated by cargo test"))
}

/// A plan's own rules, if it has them.
pub fn plan_rules(plan_id: &str) -> Option<&'static PlanRules> {
    static RULES: OnceLock<BTreeMap<String, PlanRules>> = OnceLock::new();
    RULES
        .get_or_init(|| {
            parse(SOURCE)
                .map(|(_, _, rules)| rules)
                .expect("templates/library.yaml is validated by cargo test")
        })
        .get(plan_id)
}

/// The plan these library entries are, all of it and nothing else.
pub fn plan_of(library_ids: &[String]) -> Option<&'static LibraryPlan> {
    let given: HashSet<&str> = library_ids.iter().map(String::as_str).collect();
    plans().iter().find(|p| {
        p.library_ids.len() == given.len()
            && p.library_ids.iter().all(|id| given.contains(id.as_str()))
    })
}

/// The validated ready-made plans, in file order. `cargo test` validates
/// them too (`embedded_plans_are_valid`).
pub fn plans() -> &'static [LibraryPlan] {
    static PLANS: OnceLock<Vec<LibraryPlan>> = OnceLock::new();
    PLANS.get_or_init(|| load_plans().expect("templates/library.yaml is validated by cargo test"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn embedded_library_is_valid() {
        let library = load().expect("templates/library.yaml must validate");
        assert!(library.len() >= 6);
        assert!(library.iter().any(|t| t.id == "stronglifts_a"));
        assert!(library.iter().any(|t| t.name == "Butt Stuff"));
        for t in &library {
            assert!(!t.exercises.is_empty(), "{} has no exercises", t.id);
        }
        // Defaults keep the pre-library behaviour: at least one full body
        // template lands for a client that never asked.
        assert!(library
            .iter()
            .any(|t| t.is_default && t.id == "stronglifts_a"));
    }

    #[test]
    fn rejects_unknown_exercise_and_duplicate_id() {
        let bad = "groups: [{key: g, label: G}]\ntemplates:\n  - {id: a, name: A, group: g, exercises: [not_a_lift]}\n";
        assert!(parse(bad).unwrap_err().contains("unknown exercise"));
        let dup = "groups: [{key: g, label: G}]\ntemplates:\n  - {id: a, name: A, group: g, default: true, exercises: [squat]}\n  - {id: a, name: B, group: g, exercises: [squat]}\n";
        assert!(parse(dup).unwrap_err().contains("twice"));
        let group = "groups: [{key: g, label: G}]\ntemplates:\n  - {id: a, name: A, group: nope, exercises: [squat]}\n";
        assert!(parse(group).unwrap_err().contains("unknown group"));
    }

    #[test]
    fn embedded_plans_are_valid() {
        let plans = load_plans().expect("templates/library.yaml plans must validate");
        let ids = |id: &str| {
            plans
                .iter()
                .find(|p| p.id == id)
                .unwrap_or_else(|| panic!("plan {id}"))
                .library_ids
                .clone()
        };
        assert_eq!(ids("stronglifts"), ["stronglifts_a", "stronglifts_b"]);
        assert_eq!(ids("upper_lower"), ["upper", "lower"]);
        assert_eq!(ids("push_pull_legs"), ["push", "pull", "legs"]);
        assert_eq!(ids("full_body"), ["full_body"]);
        // StrongLifts as written: 5×5, deadlift 1×5.
        let sl = plan_rules("stronglifts").expect("StrongLifts has its rules");
        let program = sl.applied(&Program::builtin()).unwrap();
        for (lift, sets) in [("squat", 5), ("bench_press", 5), ("deadlift", 1)] {
            match &*program.progression_of(lift) {
                Progression::Linear { sets: s, reps, .. } => {
                    assert_eq!((*s, *reps), (Some(sets), 5), "{lift}")
                }
                other => panic!("{lift}: {other:?}"),
            }
        }
        assert!(sl.applied(&program).is_none(), "applied once");
        for plan in &plans {
            assert!(
                !plan.name.is_empty() && !plan.blurb.is_empty(),
                "{}",
                plan.id
            );
            for id in &plan.library_ids {
                assert!(
                    library().iter().any(|t| &t.id == id),
                    "plan {} names {id}",
                    plan.id
                );
            }
        }
    }

    #[test]
    fn rejects_a_plan_naming_an_unknown_or_repeated_template() {
        let head = "groups: [{key: g, label: G}]\ntemplates:\n  - {id: a, name: A, group: g, default: true, exercises: [squat]}\n";
        let unknown = format!("{head}plans:\n  - {{id: p, name: P, templates: [a, nope]}}\n");
        assert!(parse(&unknown).unwrap_err().contains("unknown template"));
        let twice = format!("{head}plans:\n  - {{id: p, name: P, templates: [a, a]}}\n");
        assert!(parse(&twice).unwrap_err().contains("listed twice"));
        let empty = format!("{head}plans:\n  - {{id: p, name: P, templates: []}}\n");
        assert!(parse(&empty).unwrap_err().contains("no templates"));
        let dup = format!(
            "{head}plans:\n  - {{id: p, name: P, templates: [a]}}\n  - {{id: p, name: Q, templates: [a]}}\n"
        );
        assert!(parse(&dup).unwrap_err().contains("appears twice"));
        // No plans at all is fine.
        assert!(parse(head).unwrap().1.is_empty());
        let rule = format!("{head}plans:\n  - id: p\n    name: P\n    templates: [a]\n    rules:\n      progressions: {{}}\n      lifts: {{squat: nope}}\n");
        assert!(parse(&rule).unwrap_err().contains("doesn't name"));
    }
}
