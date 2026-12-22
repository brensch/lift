//! Gym bros' stats and motivation (MultiplayerService.GetGymBroStats and
//! .Motivate). Both are read from accounts friends may read already and
//! keep nothing: the stats are worked out on each request by the core
//! (`schlift_core::gym_stats`), and words of motivation go straight to the
//! friend's phones.

use std::collections::{HashMap, HashSet};
use std::sync::LazyLock;
use std::time::Duration;

use schlift_core::gym_stats::{training_now, Training};
use schlift_core::pb::Workout;

use super::*;
use crate::db::TrainedWith;
use crate::rate::Limiter;

/// The most a motivation says, in characters.
pub(super) const MOTIVATION_MOST_CHARS: usize = 140;

/// One motivation from one person to another a minute.
static MOTIVATIONS: LazyLock<Limiter> = LazyLock::new(|| Limiter::new(1, Duration::from_secs(60)));

/// The furthest from UTC a clock is.
const MOST_OFFSET_SECONDS: i32 = 18 * 3600;

/// Whether a workout was one of those `with` someone: by its session, or by
/// itself where only the rows know the session.
fn was_with(with: &TrainedWith) -> impl Fn(&Workout) -> bool + '_ {
    |w| with.workouts.contains(&w.id) || with.sessions.contains(&w.session_id)
}

/// `caller_id`'s gym bros (those of `user_ids`, or every one), each with
/// their stats and the caller's with them, and the caller's own. Asked for
/// by id, each comes with all their page shows; the leaderboard's many come
/// without.
pub(super) async fn gym_bro_stats(
    db: &ServerDb,
    caller_id: &str,
    req: GetGymBroStatsRequest,
) -> ServerResult<GetGymBroStatsResponse> {
    let now = now_ms();
    let offset = req
        .utc_offset_seconds
        .clamp(-MOST_OFFSET_SECONDS, MOST_OFFSET_SECONDS);
    let page = !req.user_ids.is_empty();
    let mut trained_with = db.trained_with(caller_id).await.map_err(internal_error)?;
    // Only friends: someone trained with and since removed is not.
    let bros: Vec<(String, TrainedWith)> = db
        .list_training_partners(caller_id)
        .await
        .map_err(internal_error)?
        .into_iter()
        .map(|(friend, _, _)| friend)
        .filter(|friend| !page || req.user_ids.contains(friend))
        .map(|friend| {
            let with = trained_with.remove(&friend).unwrap_or_default();
            (friend, with)
        })
        .collect();

    let (mine, together, bros) = db
        .read_account(caller_id, move |account| {
            let training = Training::new(account, now, offset);
            let together: Vec<TogetherStats> = bros
                .iter()
                .map(|(_, with)| TogetherStats {
                    first_at_ms: with.first_at_ms,
                    mine: page.then(|| training.side(was_with(with))),
                    ..training.together(was_with(with))
                })
                .collect();
            (training.stats(), together, bros)
        })
        .await
        .map_err(internal_error)?;

    let mut stats = Vec::with_capacity(bros.len());
    for ((friend, _), together) in bros.into_iter().zip(together) {
        let Some(user) = db.get_user(&friend).await.map_err(internal_error)? else {
            continue;
        };
        let company = if page {
            db.trained_with(&friend).await.map_err(internal_error)?
        } else {
            HashMap::new()
        };
        let caller = caller_id.to_string();
        let bro = db
            .read_account(&friend, move |account| {
                let training = Training::new(account, now, offset);
                let first_at_ms = together.first_at_ms;
                let under_way = training_now(account, now);
                GymBroStats {
                    user: Some(as_seen_by_others(user)),
                    stats: Some(if page {
                        let sessions: Vec<&HashSet<String>> =
                            company.values().map(|with| &with.sessions).collect();
                        training.page(&sessions)
                    } else {
                        training.stats()
                    }),
                    together: Some(TogetherStats {
                        huger_percent: (first_at_ms > 0)
                            .then(|| training.huger_since(first_at_ms))
                            .flatten(),
                        theirs: page.then(|| {
                            let with = company.get(&caller);
                            training.side(|w| with.is_some_and(|with| was_with(with)(w)))
                        }),
                        ..together
                    }),
                    training: under_way.is_some(),
                    workout_name: under_way.map(|w| w.name.clone()).unwrap_or_default(),
                }
            })
            .await
            .map_err(internal_error)?;
        stats.push(bro);
    }
    Ok(GetGymBroStatsResponse {
        mine: Some(mine),
        bros: stats,
    })
}

/// `caller_id`'s words to a gym bro who is training now, over their open
/// streams and as a notification, once a minute at most.
pub(super) async fn motivate(
    db: &ServerDb,
    caller_id: &str,
    req: MotivateRequest,
) -> ServerResult<()> {
    // One line, however it was typed: it is shown over the app they are
    // training with.
    let text = req.text.split_whitespace().collect::<Vec<_>>().join(" ");
    if text.is_empty() || text.chars().count() > MOTIVATION_MOST_CHARS {
        return Err(Status::invalid_argument("say something, in 140 characters or fewer").into());
    }
    if req.user_id == caller_id {
        return Err(Status::invalid_argument("motivate someone else").into());
    }
    if !db
        .are_friends(caller_id, &req.user_id)
        .await
        .map_err(internal_error)?
    {
        return Err(refused(
            tonic::Code::PermissionDenied,
            "not_friends",
            "only a gym bro",
        )
        .into());
    }
    let now = now_ms();
    let training = db
        .read_account(&req.user_id, move |account| {
            training_now(account, now).is_some()
        })
        .await
        .map_err(internal_error)?;
    if !training {
        return Err(refused(
            tonic::Code::FailedPrecondition,
            "not_training",
            "they aren't training",
        )
        .into());
    }
    if !MOTIVATIONS.allow(&format!("{caller_id}>{}", req.user_id)) {
        return Err(refused(
            tonic::Code::ResourceExhausted,
            "motivated_recently",
            "one a minute",
        )
        .into());
    }
    let Some(from) = db.get_user(caller_id).await.map_err(internal_error)? else {
        return Err(Status::unauthenticated("no such user").into());
    };
    let motivation = Motivation {
        id: Uuid::new_v4().to_string(),
        from: Some(as_seen_by_others(from)),
        text,
        sent_at_ms: now,
    };
    crate::push::motivated(db, &req.user_id, &motivation);
    db.send_motivation(&req.user_id, motivation);
    Ok(())
}
