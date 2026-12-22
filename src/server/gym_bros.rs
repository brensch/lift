//! Gym bros' stats and motivation (MultiplayerService.GetGymBroStats and
//! .Motivate). Both are read from accounts friends may read already and
//! keep nothing: the stats are worked out on each request by the core
//! (`schlift_core::gym_stats`), and words of motivation go straight to the
//! friend's phones.

use std::sync::LazyLock;
use std::time::Duration;

use schlift_core::gym_stats::{gym_stats, huger_since, together_stats, training_now};

use super::*;
use crate::db::TrainedWith;
use crate::rate::Limiter;

/// The most a motivation says, in characters.
pub(super) const MOTIVATION_MOST_CHARS: usize = 140;

/// One motivation from one person to another a minute.
static MOTIVATIONS: LazyLock<Limiter> = LazyLock::new(|| Limiter::new(1, Duration::from_secs(60)));

/// The furthest from UTC a clock is.
const MOST_OFFSET_SECONDS: i32 = 18 * 3600;

/// `caller_id`'s gym bros (those of `user_ids`, or every one), each with
/// their stats and the caller's with them, and the caller's own.
pub(super) async fn gym_bro_stats(
    db: &ServerDb,
    caller_id: &str,
    req: GetGymBroStatsRequest,
) -> ServerResult<GetGymBroStatsResponse> {
    let now = now_ms();
    let offset = req
        .utc_offset_seconds
        .clamp(-MOST_OFFSET_SECONDS, MOST_OFFSET_SECONDS);
    let mut trained_with = db.trained_with(caller_id).await.map_err(internal_error)?;
    // Only friends: someone trained with and since removed is not.
    let bros: Vec<(String, TrainedWith)> = db
        .list_training_partners(caller_id)
        .await
        .map_err(internal_error)?
        .into_iter()
        .map(|(friend, _, _)| friend)
        .filter(|friend| req.user_ids.is_empty() || req.user_ids.contains(friend))
        .map(|friend| {
            let with = trained_with.remove(&friend).unwrap_or_default();
            (friend, with)
        })
        .collect();

    let (mine, together, bros) = db
        .read_account(caller_id, move |account| {
            let together: Vec<TogetherStats> = bros
                .iter()
                .map(|(_, with)| {
                    let with_them = |w: &schlift_core::pb::Workout| {
                        with.workouts.contains(&w.id) || with.sessions.contains(&w.session_id)
                    };
                    together_stats(account, with_them, now, offset)
                })
                .collect();
            (gym_stats(account, now, offset), together, bros)
        })
        .await
        .map_err(internal_error)?;

    let mut stats = Vec::with_capacity(bros.len());
    for ((friend, with), mut together) in bros.into_iter().zip(together) {
        let Some(user) = db.get_user(&friend).await.map_err(internal_error)? else {
            continue;
        };
        let first_at_ms = with.first_at_ms;
        let (theirs, huger, training) = db
            .read_account(&friend, move |account| {
                (
                    gym_stats(account, now, offset),
                    (first_at_ms > 0)
                        .then(|| huger_since(account, first_at_ms, now))
                        .flatten(),
                    training_now(account, now).map(|w| w.name.clone()),
                )
            })
            .await
            .map_err(internal_error)?;
        together.huger_percent = huger;
        together.first_at_ms = first_at_ms;
        stats.push(GymBroStats {
            user: Some(as_seen_by_others(user)),
            stats: Some(theirs),
            together: Some(together),
            training: training.is_some(),
            workout_name: training.unwrap_or_default(),
        });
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
