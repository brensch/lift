//! The small muscles, the groups the person looks at them through, and how
//! each stands this week.

use super::*;
use crate::muscles::{complete, MuscleGroup};
use crate::pb::{
    GetMuscleGroupRequest, GetMuscleGroupResponse, GroupSource, GroupStanding, ListMusclesRequest,
    ListMusclesResponse, MuscleStanding,
};
use crate::program::catalogue;

/// A muscle group as the screens show it.
pub fn group_proto(program: &Program, g: &MuscleGroup) -> crate::pb::MuscleGroup {
    let (target_low, target_high) = g.band(program);
    crate::pb::MuscleGroup {
        id: g.id.clone(),
        name: g.name.clone(),
        short_name: g.short_name.clone(),
        muscles: g.muscles.clone(),
        on_home: g.on_home,
        target_low,
        target_high,
        own_target: g.target.is_some(),
        standard: g.standard().is_some(),
        changed: g.standard().is_some_and(|s| s != g),
        region: g.region().key().to_string(),
        main: g.main(),
    }
}

pub(super) fn group_protos(
    program: &Program,
    groups: &MuscleGroups,
) -> Vec<crate::pb::MuscleGroup> {
    groups.iter().map(|g| group_proto(program, g)).collect()
}

/// The week and the recovery everything here is read from.
pub(super) struct Week {
    pub sets: BTreeMap<String, f32>,
    pub recovery: Vec<MuscleRecovery>,
}

/// The muscles that keep `group` from its week's `target`, each with the
/// sets it is missing: what would fill the group most first.
fn short_of(group: &MuscleGroup, target: i32, sets: &BTreeMap<String, f32>) -> Vec<MuscleWeight> {
    let mut out: Vec<(f32, MuscleWeight)> = group
        .muscles
        .iter()
        .filter_map(|id| {
            let missing = target as f32 - sets.get(id).copied().unwrap_or(0.0);
            let size = catalogue::muscle(id)?.size as f32;
            (missing > 0.001).then(|| {
                let short = MuscleWeight {
                    muscle: id.clone(),
                    sets: missing,
                };
                (size * missing, short)
            })
        })
        .collect();
    out.sort_by(|a, b| b.0.total_cmp(&a.0));
    out.into_iter().map(|(_, short)| short).collect()
}

impl<'a> View<'a> {
    pub(super) fn week(&self) -> Week {
        let (program, history) = (self.program(), &self.account.workouts);
        Week {
            sets: weekly_sets(program, history, self.now_ms),
            recovery: per_muscle_recovery(program, history),
        }
    }

    pub fn list_muscles(&self, _: ListMusclesRequest) -> Result<ListMusclesResponse, CoreError> {
        let program = self.program();
        let groups = &self.account.muscle_groups;
        let standard = catalogue::standard_groups();
        Ok(ListMusclesResponse {
            muscles: catalogue::muscles()
                .iter()
                .map(|m| crate::pb::Muscle {
                    id: m.id.clone(),
                    name: m.name.clone(),
                    anatomical_name: m.anatomical_name.clone(),
                    region: m.region.key().to_string(),
                    deep: m.deep,
                    size: m.size as i32,
                    recovery_hours: program
                        .recovery
                        .hours
                        .get(&m.id)
                        .copied()
                        .unwrap_or(m.recovery_hours),
                    own_recovery: program.recovery.hours.contains_key(&m.id),
                    groups: groups
                        .iter()
                        .filter(|g| g.holds(&m.id))
                        .map(|g| g.id.clone())
                        .collect(),
                })
                .collect(),
            groups: group_protos(program, groups),
            standard_groups: standard.iter().map(|g| group_proto(program, g)).collect(),
        })
    }

    /// How a small muscle stands, for the figure: one scale for them all,
    /// full at the top of the programme's own target.
    pub(super) fn muscle_standing(&self, id: &str, week: &Week) -> MuscleStanding {
        let program = self.program();
        let sets = week.sets.get(id).copied().unwrap_or(0.0);
        let recovery = week.recovery.iter().find(|r| r.muscle == id);
        let left = recovery.filter(|r| !r.is_recovered(self.now_ms));
        MuscleStanding {
            id: id.to_string(),
            sets,
            level: complete(sets, program.volume.target_high),
            hours_left: left.map_or(0, |r| r.hours_remaining(self.now_ms) as i32),
            recovery_left: left.map_or(0.0, |r| {
                let whole = (r.recovered_at_ms - r.last_trained_at_ms).max(1) as f32;
                ((r.recovered_at_ms - self.now_ms) as f32 / whole).clamp(0.0, 1.0)
            }),
            completion: complete(sets, program.volume.target_low),
        }
    }

    pub(super) fn group_standing(&self, g: &MuscleGroup, week: &Week) -> GroupStanding {
        let program = self.program();
        let rested_at = g.rested_at(|m| {
            let of = week.recovery.iter().find(|r| r.muscle == m);
            of.map_or(0, |r| r.recovered_at_ms)
        });
        let rest = MuscleRecovery {
            muscle: g.id.clone(),
            last_trained_at_ms: rested_at.min(1),
            recovered_at_ms: rested_at,
        };
        GroupStanding {
            id: g.id.clone(),
            completion: g.completion(program, &week.sets),
            target: g.band(program).0,
            hours_left: rest.hours_remaining(self.now_ms) as i32,
        }
    }

    pub fn get_muscle_group(
        &self,
        req: GetMuscleGroupRequest,
    ) -> Result<GetMuscleGroupResponse, CoreError> {
        let program = self.program();
        let group = self
            .account
            .muscle_groups
            .get(&req.id)
            .ok_or_else(|| CoreError::NotFound(format!("no muscle group {:?}", req.id)))?;
        let week = self.week();
        let (target, _) = group.band(program);
        let muscles: Vec<MuscleStanding> = group
            .muscles
            .iter()
            .map(|id| {
                let standing = self.muscle_standing(id, &week);
                MuscleStanding {
                    completion: complete(standing.sets, target),
                    ..standing
                }
            })
            .collect();
        Ok(GetMuscleGroupResponse {
            group: Some(group_proto(program, group)),
            standing: Some(self.group_standing(group, &week)),
            muscles,
            from: self.sources(group),
            short_of: short_of(group, target, &week.sets),
        })
    }

    /// What this week's sets for a group came from, most first.
    fn sources(&self, group: &MuscleGroup) -> Vec<GroupSource> {
        let program = self.program();
        let cutoff = self.now_ms - program.volume.window_days * crate::plan::DAY_MS;
        let history = &self.account.workouts;
        let mut out: Vec<GroupSource> = Vec::new();
        for (exercise, sets_done, counted) in crate::volume::by_exercise(program, history, cutoff) {
            let counted: Vec<MuscleWeight> = group
                .muscles
                .iter()
                .filter_map(|m| Some((m, *counted.get(m)?)))
                .map(|(m, sets)| MuscleWeight {
                    muscle: m.clone(),
                    sets,
                })
                .collect();
            if !counted.is_empty() {
                out.push(GroupSource {
                    exercise,
                    sets_done,
                    counted,
                });
            }
        }
        let most = |s: &GroupSource| s.counted.iter().map(|c| c.sets).fold(0.0, f32::max);
        out.sort_by(|a, b| {
            let by_most = most(b).total_cmp(&most(a));
            by_most.then_with(|| a.exercise.cmp(&b.exercise))
        });
        out
    }
}
