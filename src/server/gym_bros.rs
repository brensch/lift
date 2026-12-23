//! Gym bros' stats and motivation (MultiplayerService.GetGymBroStats and
//! .Motivate). Both are read from accounts friends may read already and
//! keep nothing: the stats are worked out on each request by the core
//! (`schlift_core::gym_stats`), and words of motivation go straight to the
//! friend's phones.

use std::sync::LazyLock;
use std::time::Duration;

use schlift_core::gym_stats::{training_now, Known, Shared, Training};

use super::*;
use crate::db::moments;
use crate::rate::Limiter;
use crate::server::support::version_below;

/// The most a motivation says, in characters.
pub(super) const MOTIVATION_MOST_CHARS: usize = 140;

/// One motivation from one person to another every five minutes.
static MOTIVATIONS: LazyLock<Limiter> =
    LazyLock::new(|| Limiter::new(1, Duration::from_secs(5 * 60)));

/// Whose allowance of [`MOTIVATIONS`] one from `from` to `to` spends.
fn motivating(from: &str, to: &str) -> String {
    format!("{from}>{to}")
}

/// The furthest from UTC a clock is.
const MOST_OFFSET_SECONDS: i32 = 18 * 3600;

/// The most people asked for by id in one request.
const MOST_PAGES: usize = 50;

/// `caller_id`'s gym bros (those of `user_ids`, or every one), each with
/// their stats, and the caller's own. Asked for by id, each comes with all
/// their page shows, and what the two do together; the leaderboard's many
/// come without. The caller's own id asks for their own page.
pub(super) async fn gym_bro_stats(
    db: &ServerDb,
    caller_id: &str,
    req: GetGymBroStatsRequest,
) -> ServerResult<GetGymBroStatsResponse> {
    if req.user_ids.len() > MOST_PAGES {
        return Err(
            Status::invalid_argument(format!("at most {MOST_PAGES} people a request")).into(),
        );
    }
    let now = now_ms();
    let offset = req
        .utc_offset_seconds
        .clamp(-MOST_OFFSET_SECONDS, MOST_OFFSET_SECONDS);
    let page = !req.user_ids.is_empty();
    // Only friends: someone trained with and since removed is not.
    let bros: Vec<String> = db
        .list_training_partners(caller_id)
        .await
        .map_err(internal_error)?
        .into_iter()
        .map(|(friend, _, _)| friend)
        .filter(|friend| !page || req.user_ids.contains(friend))
        .collect();
    let own_page = req.user_ids.iter().any(|id| id == caller_id);
    // The caller's side with each, for their pages.
    let company = if page {
        db.trained_with(caller_id).await.map_err(internal_error)?
    } else {
        Default::default()
    };
    let known = if own_page {
        db.known(caller_id).await.map_err(internal_error)?
    } else {
        Known::default()
    };
    let shared: Vec<Shared> = bros
        .iter()
        .filter(|_| page)
        .map(|friend| company.get(friend).cloned().unwrap_or_default())
        .collect();
    let (mine, sides) = db
        .read_account(caller_id, move |account| {
            let training = Training::new(account, now, offset);
            let sides: Vec<_> = shared.iter().map(|with| training.with(with)).collect();
            let mine = if own_page {
                training.page(&known)
            } else {
                training.stats()
            };
            (mine, sides)
        })
        .await
        .map_err(internal_error)?;

    let mut sides = sides.into_iter();
    let mut stats = Vec::with_capacity(bros.len());
    for friend in bros {
        let side = sides.next();
        let Some(user) = db.get_user(&friend).await.map_err(internal_error)? else {
            continue;
        };
        let (known, with_caller) = if page {
            let theirs = db.trained_with(&friend).await.map_err(internal_error)?;
            (
                db.known(&friend).await.map_err(internal_error)?,
                theirs.get(caller_id).cloned().unwrap_or_default(),
            )
        } else {
            Default::default()
        };
        let caller = caller_id.to_string();
        // Up to the next whole second, so it is never said too soon.
        let motivate_in = MOTIVATIONS.wait(&motivating(&caller, &friend));
        let motivate_in_seconds = motivate_in.as_secs_f64().ceil() as u32;
        let bro = db
            .read_account(&friend, move |account| {
                let training = Training::new(account, now, offset);
                let under_way = training_now(account, now);
                GymBroStats {
                    user: Some(as_seen_by_others(user)),
                    stats: Some(if page {
                        training.page(&known)
                    } else {
                        training.stats()
                    }),
                    together: side.map(|(workouts, mine)| TogetherStats {
                        workouts,
                        mine: Some(mine),
                        theirs: Some(training.with(&with_caller).1),
                    }),
                    training: under_way.is_some(),
                    motivate_in_seconds,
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

/// How long after a workout ended it can be the first on its release: one
/// looked at again later was finished on an older one.
const JUST_ENDED_MS: i64 = 60 * 60 * 1000;

/// Achievements for being first count from this release, the one they came
/// with: on one before it, someone was first already.
const FIRSTS_FROM: &str = "26.52.4";

/// What `caller_id` just earned: by a workout that has ended, or by what
/// they did in the app, kept from here on ([`crate::db::moments`]).
/// `release` is the app they have.
pub(super) async fn achievements_won(
    db: &ServerDb,
    caller_id: &str,
    release: &str,
    req: GetAchievementsWonRequest,
) -> ServerResult<GetAchievementsWonResponse> {
    let now = now_ms();
    let offset = req
        .utc_offset_seconds
        .clamp(-MOST_OFFSET_SECONDS, MOST_OFFSET_SECONDS);
    let of_workout = !req.workout_id.is_empty();
    if of_workout {
        let id = req.workout_id.clone();
        let just_ended = db
            .read_account(caller_id, move |account| {
                account.workouts.iter().any(|r| {
                    r.workout.id == id
                        && (now - JUST_ENDED_MS..=now).contains(&r.workout.ended_at_ms)
                        && !schlift_core::import::is_imported(&r.workout)
                })
            })
            .await
            .map_err(internal_error)?;
        if just_ended && is_release(release) && !version_below(release, FIRSTS_FROM) {
            db.claim_first(caller_id, release, &req.workout_id, now)
                .await
                .map_err(internal_error)?;
        }
    } else {
        let (kind, detail) = match req.moment() {
            AppMoment::Opened if is_release(release) => (moments::RELEASE, release.to_string()),
            AppMoment::ReadReleaseNotes => (moments::RELEASE_NOTES, String::new()),
            AppMoment::ChangedEmoji => (moments::EMOJI, now.to_string()),
            AppMoment::SentMotivation => (moments::MOTIVATION, String::new()),
            AppMoment::SawQuoteAccepted => (moments::QUOTE_SEEN, String::new()),
            AppMoment::SavedShare => (moments::SHARE, String::new()),
            // A build that is no release, or a moment this server doesn't
            // know.
            _ => return Ok(GetAchievementsWonResponse::default()),
        };
        if !db
            .record_moment(caller_id, kind, &detail, now)
            .await
            .map_err(internal_error)?
        {
            return Ok(GetAchievementsWonResponse::default());
        }
    }
    let known = db.known(caller_id).await.map_err(internal_error)?;
    // A quote was won when it was accepted, not when they saw it.
    let won_at_ms = match req.moment() {
        AppMoment::SawQuoteAccepted => known.quotes.first().copied().unwrap_or(now),
        _ => now,
    };
    let achievements = db
        .read_account(caller_id, move |account| {
            let training = Training::new(account, now, offset);
            if of_workout {
                training.won_in(&req.workout_id, &known)
            } else {
                training.won_at(won_at_ms, &known)
            }
        })
        .await
        .map_err(internal_error)?;
    Ok(GetAchievementsWonResponse { achievements })
}

/// Whether `version` is one a store has: numbers and dots, and not the
/// 0.0.0 a build from here says.
fn is_release(version: &str) -> bool {
    let parts: Vec<&str> = version.split('.').collect();
    parts.len() == 3
        && version.len() <= 20
        && version != "0.0.0"
        && parts
            .iter()
            .all(|p| !p.is_empty() && p.bytes().all(|b| b.is_ascii_digit()))
}

/// `caller_id`'s words to a gym bro who is training now, over their open
/// streams and as a notification, once every five minutes at most.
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
    if !MOTIVATIONS.allow(&motivating(caller_id, &req.user_id)) {
        return Err(refused(
            tonic::Code::ResourceExhausted,
            "motivated_recently",
            "one every five minutes",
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
