//! Page views in, the admin page's answers out.

use super::training::{training_stats, Training};
use super::*;
use crate::db::AccountRow;
use std::collections::HashSet;

async fn temp_db() -> ServerDb {
    let dir = std::env::temp_dir().join(format!("lift-analytics-test-{}", Uuid::new_v4()));
    ServerDb::new_in_dir(&dir).await.unwrap()
}

fn authed<T>(message: T, token: &str) -> Request<T> {
    let mut request = Request::new(message);
    request
        .metadata_mut()
        .insert("x-session-token", token.parse().unwrap());
    request
}

fn view(seq: i32, page: &str, now_ms: i64) -> PageView {
    PageView {
        app_session_id: "session-1".to_string(),
        seq,
        page: page.to_string(),
        entered_at_ms: now_ms - 1000,
        duration_ms: 1500,
    }
}

#[test]
fn sanitize_drops_junk_and_clamps_durations() {
    let now_ms = 1_800_000_000_000;
    let mut absurd = view(2, "/settings", now_ms);
    absurd.duration_ms = i64::MAX;
    let mut ancient = view(3, "/settings", now_ms);
    ancient.entered_at_ms = 5;
    let mut future = view(4, "/settings", now_ms);
    future.entered_at_ms = now_ms + 2 * MAX_CLOCK_SKEW_MS;

    let kept = sanitize_views(
        vec![
            view(1, "/exercise/:ex", now_ms),
            absurd,
            ancient,
            future,
            view(5, "not a slug; DROP TABLE", now_ms),
            view(6, &"x".repeat(MAX_PAGE_LEN + 1), now_ms),
            view(-1, "/settings", now_ms),
        ],
        now_ms,
    );

    assert_eq!(kept.iter().map(|v| v.seq).collect::<Vec<_>>(), vec![1, 2]);
    assert_eq!(kept[1].duration_ms, MAX_DURATION_MS);
}

#[test]
fn sanitize_caps_the_batch() {
    let now_ms = 1_800_000_000_000;
    let views = (0..MAX_VIEWS_PER_BATCH as i32 + 50)
        .map(|seq| view(seq, "/", now_ms))
        .collect();
    assert_eq!(sanitize_views(views, now_ms).len(), MAX_VIEWS_PER_BATCH);
}

#[tokio::test]
async fn page_views_require_a_session() {
    let service = ServerAnalyticsService {
        db: temp_db().await,
    };
    let err = service
        .record_page_views(Request::new(RecordPageViewsRequest::default()))
        .await
        .unwrap_err();
    assert_eq!(err.code(), tonic::Code::Unauthenticated);
}

#[tokio::test]
async fn a_retried_batch_is_not_double_counted() {
    let db = temp_db().await;
    let (_, token) = db
        .get_or_create_user_with_auth_session("lifter")
        .await
        .unwrap();
    let service = ServerAnalyticsService { db: db.clone() };
    let now_ms = now_ms();
    let batch = RecordPageViewsRequest {
        views: vec![view(1, "/", now_ms), view(2, "/settings", now_ms)],
    };

    let first = service
        .record_page_views(authed(batch.clone(), &token))
        .await
        .unwrap()
        .into_inner();
    let retry = service
        .record_page_views(authed(batch, &token))
        .await
        .unwrap()
        .into_inner();

    assert_eq!(first.accepted, 2);
    assert_eq!(retry.accepted, 0);
}

/// The gate that matters: a signed-in user who is not an admin must not be
/// able to read anyone's trail.
#[tokio::test]
async fn stats_are_denied_to_non_admins() {
    let db = temp_db().await;
    let (_, token) = db
        .get_or_create_user_with_auth_session("lifter")
        .await
        .unwrap();
    let service = ServerAdminService { db };

    let err = service
        .get_stats(authed(GetStatsRequest::default(), &token))
        .await
        .unwrap_err();
    assert_eq!(err.code(), tonic::Code::PermissionDenied);

    let status = service
        .get_admin_status(authed(GetAdminStatusRequest::default(), &token))
        .await
        .unwrap()
        .into_inner();
    assert!(!status.is_admin);
}

#[tokio::test]
async fn stats_are_denied_without_a_session() {
    let service = ServerAdminService {
        db: temp_db().await,
    };
    let err = service
        .get_stats(Request::new(GetStatsRequest::default()))
        .await
        .unwrap_err();
    assert_eq!(err.code(), tonic::Code::Unauthenticated);
}

#[tokio::test]
async fn an_admin_sees_pages_and_a_trail() {
    let db = temp_db().await;
    let (_, admin_token) = db
        .get_or_create_user_with_auth_session("boss")
        .await
        .unwrap();
    let (_, user_token) = db
        .get_or_create_user_with_auth_session("lifter")
        .await
        .unwrap();
    assert!(db.grant_admin("Boss").await.unwrap().is_some());

    let now_ms = now_ms();
    ServerAnalyticsService { db: db.clone() }
        .record_page_views(authed(
            RecordPageViewsRequest {
                views: vec![
                    view(1, "/", now_ms),
                    view(2, "/settings", now_ms),
                    view(3, "/settings", now_ms),
                ],
            },
            &user_token,
        ))
        .await
        .unwrap();

    let stats = ServerAdminService { db }
        .get_stats(authed(
            GetStatsRequest {
                days: 7,
                trail_username: "lifter".to_string(),
            },
            &admin_token,
        ))
        .await
        .unwrap()
        .into_inner();

    assert_eq!(stats.pages[0].page, "/settings");
    assert_eq!(stats.pages[0].views, 2);
    assert_eq!(stats.pages[0].unique_users, 1);
    assert_eq!(stats.trail.len(), 3);
    assert_eq!(stats.users[0].username, "lifter");
    assert_eq!(stats.total_users, 2);
    assert_eq!(stats.active_users, 1, "the admin opened nothing");
}

/// The user list stops at 200; the active-user count does not.
#[tokio::test]
async fn active_users_count_past_the_listed_users() {
    let db = temp_db().await;
    let (_, admin_token) = db
        .get_or_create_user_with_auth_session("boss")
        .await
        .unwrap();
    db.grant_admin("boss").await.unwrap();
    let now_ms = now_ms();
    for n in 0..201 {
        let (user, _) = db
            .get_or_create_user_with_auth_session(&format!("lifter{n}"))
            .await
            .unwrap();
        db.record_page_views(&user.id, "android", "1.0.0", &[view(1, "/", now_ms)])
            .await
            .unwrap();
    }

    let stats = ServerAdminService { db }
        .get_stats(authed(GetStatsRequest::default(), &admin_token))
        .await
        .unwrap()
        .into_inner();

    assert_eq!(stats.users.len(), 200);
    assert_eq!(stats.active_users, 201);
}

/// A linked trail can name an account that has since been deleted: the
/// stats still come back, with an empty trail.
#[tokio::test]
async fn a_trail_for_a_deleted_user_is_empty_not_an_error() {
    let db = temp_db().await;
    let (_, admin_token) = db
        .get_or_create_user_with_auth_session("boss")
        .await
        .unwrap();
    db.grant_admin("boss").await.unwrap();
    let (gone, _) = db
        .get_or_create_user_with_auth_session("lifter")
        .await
        .unwrap();
    db.delete_user_account_and_data(&gone.id).await.unwrap();

    let stats = ServerAdminService { db }
        .get_stats(authed(
            GetStatsRequest {
                days: 7,
                trail_username: "lifter".to_string(),
            },
            &admin_token,
        ))
        .await
        .unwrap()
        .into_inner();

    assert!(stats.trail.is_empty());
    assert_eq!(stats.total_users, 1);
}

fn account(user_id: &str, last_seen_ms: i64) -> AccountRow {
    AccountRow {
        user_id: user_id.to_string(),
        username: user_id.to_string(),
        created_at: 0,
        is_admin: false,
        passkeys: 1,
        logins: 1,
        last_seen_ms,
        platform: "ios".to_string(),
        app_version: "1.0.0".to_string(),
        events: 10,
    }
}

fn workout(id: &str, started_at_ms: i64, sets: i32, volume: f32) -> WorkoutWithSummary {
    WorkoutWithSummary {
        workout: Some(Workout {
            id: id.to_string(),
            name: "Legs".to_string(),
            started_at_ms,
            ended_at_ms: started_at_ms + 3_600_000,
            ..Default::default()
        }),
        summary: Some(WorkoutSummary {
            total_volume: volume,
            duration_ms: 3_600_000,
            exercises: vec![ExerciseSummary {
                exercise: "squat".to_string(),
                total_sets: sets,
                total_volume: volume,
                ..Default::default()
            }],
            ..Default::default()
        }),
    }
}

#[test]
fn training_is_counted_per_user_day_and_exercise_inside_the_window() {
    let day = 86_400_000;
    let since = 100 * day;
    let ann = Training {
        // Newest first, as the core lists them: two inside the window
        // on one day, one before it.
        workouts: vec![
            workout("a3", 101 * day + 7_200_000, 3, 300.0),
            workout("a2", 101 * day, 2, 200.0),
            workout("a1", 50 * day, 5, 500.0),
        ],
        lifting_now: true,
    };
    let ben = Training {
        workouts: vec![workout("b1", 102 * day, 4, 400.0)],
        lifting_now: false,
    };
    let together = HashSet::from(["a2".to_string()]);
    let stats = training_stats(
        vec![
            (account("ann", 5), ann),
            (account("ben", 9), ben),
            (account("cat", 0), Training::default()),
        ],
        &together,
        30,
        since,
    );

    // Most recently seen first; someone who never trained is still listed.
    let names: Vec<&str> = stats.users.iter().map(|u| u.username.as_str()).collect();
    assert_eq!(names, ["ben", "ann", "cat"]);
    let ann = &stats.users[1];
    assert_eq!((ann.workouts, ann.workouts_in_window), (3, 2));
    assert_eq!(ann.volume_lb, 1_000.0);
    assert_eq!(ann.last_workout_at_ms, 101 * day + 7_200_000);
    assert!(ann.lifting_now);

    assert_eq!(stats.workouts_total, 4);
    assert_eq!(stats.workouts_in_window, 3);
    assert_eq!(stats.lifters_in_window, 2);
    assert_eq!(stats.volume_lb_in_window, 900.0);
    let listed: Vec<(&str, bool)> = stats
        .workouts
        .iter()
        .map(|w| (w.username.as_str(), w.together))
        .collect();
    assert_eq!(listed, [("ben", false), ("ann", false), ("ann", true)]);
    assert_eq!(stats.workouts[0].sets, 4);
    let days: Vec<(i64, i64, i64)> = stats
        .daily
        .iter()
        .map(|d| (d.epoch_day, d.workouts, d.lifters))
        .collect();
    assert_eq!(days, [(101, 2, 1), (102, 1, 1)]);
    assert_eq!(stats.exercises.len(), 1);
    assert_eq!(stats.exercises[0].sets, 9);
    assert_eq!(stats.exercises[0].lifters, 2);
}

/// The admin pages are for admins; and they read an account's training
/// out of its events.
#[tokio::test]
async fn only_an_admin_reads_everyones_training_and_decides_recoveries() {
    use schlift_core::account::Account;
    use schlift_core::api::Call;

    let db = temp_db().await;
    let (_, admin_token) = db
        .get_or_create_user_with_auth_session("boss")
        .await
        .unwrap();
    db.grant_admin("boss").await.unwrap();
    let (lifter, lifter_token) = db
        .get_or_create_user_with_auth_session("lifter")
        .await
        .unwrap();

    // A workout started and ended on the lifter's phone, then synced.
    let now = now_ms();
    let mut phone = Account::default();
    let mut events = Vec::new();
    let mut write = |at: i64, f: &mut dyn FnMut(&mut Call)| {
        let mut call = Call::new(&mut phone, at, Uuid::new_v4().to_string());
        f(&mut call);
        events.append(&mut call.events);
    };
    let mut workout_id = String::new();
    write(now - 3_600_000, &mut |call| {
        let started = call
            .start_workout(StartWorkoutRequest {
                exercises: vec!["pull_up".to_string()],
                ..Default::default()
            })
            .unwrap();
        workout_id = started.id;
    });
    write(now - 60_000, &mut |call| {
        call.end_workout(EndWorkoutRequest {
            workout_id: workout_id.clone(),
            ..Default::default()
        })
        .unwrap();
    });
    db.push_events(&lifter.id, events).await.unwrap();

    let admin = ServerAdminService { db: db.clone() };
    let refused = admin
        .get_training_stats(authed(GetTrainingStatsRequest::default(), &lifter_token))
        .await;
    assert_eq!(refused.unwrap_err().code(), tonic::Code::PermissionDenied);
    let refused = admin
        .list_recoveries(authed(ListRecoveriesRequest {}, &lifter_token))
        .await;
    assert_eq!(refused.unwrap_err().code(), tonic::Code::PermissionDenied);
    let refused = admin
        .decide_recovery(authed(DecideRecoveryRequest::default(), &lifter_token))
        .await;
    assert_eq!(refused.unwrap_err().code(), tonic::Code::PermissionDenied);

    let stats = admin
        .get_training_stats(authed(GetTrainingStatsRequest::default(), &admin_token))
        .await
        .unwrap()
        .into_inner();
    assert_eq!(stats.days, 30);
    assert_eq!(stats.users.len(), 2);
    let listed = stats.users.iter().find(|u| u.username == "lifter").unwrap();
    assert_eq!(listed.workouts, 1);
    assert_eq!(listed.logins, 1);
    assert!(listed.events > 0);
    assert!(!listed.lifting_now);
    assert_eq!(stats.workouts.len(), 1);
    assert_eq!(stats.workouts[0].username, "lifter");

    // A request is listed without its code, approved by it, and
    // refused by its id.
    let (code, _) = db
        .store_recovery(crate::db::Held::of(
            "r1",
            Some(&lifter.id),
            "lifter",
            "cred-1",
        ))
        .await
        .unwrap()
        .unwrap();
    db.store_recovery(crate::db::Held::of(
        "r2",
        Some(&lifter.id),
        "lifter",
        "cred-2",
    ))
    .await
    .unwrap()
    .unwrap();
    let listed = admin
        .list_recoveries(authed(ListRecoveriesRequest {}, &admin_token))
        .await
        .unwrap()
        .into_inner()
        .recoveries;
    assert_eq!(listed.len(), 2);
    assert!(listed.iter().all(|r| r.status == "pending"));

    // The code opens the account it asks for, to question its maker on.
    let look = |code: &str, token: &str| {
        admin.get_recovery(authed(
            GetRecoveryRequest {
                code: code.to_string(),
            },
            token,
        ))
    };
    let refused = look(&code, &lifter_token).await;
    assert_eq!(refused.unwrap_err().code(), tonic::Code::PermissionDenied);
    let unknown = look("NOPE-NOPE", &admin_token).await;
    assert_eq!(unknown.unwrap_err().code(), tonic::Code::NotFound);
    let opened = look(&code.to_lowercase(), &admin_token)
        .await
        .unwrap()
        .into_inner();
    assert_eq!(opened.recovery.unwrap().request_id, "r1");
    let account = opened.account.unwrap();
    let user = account.user.unwrap();
    assert_eq!(user.username, "lifter");
    assert_eq!(user.workouts, 1);
    assert_eq!(account.recent_workouts.len(), 1);
    assert!(!account.emoji.is_empty());
    assert!(account.last_active_at > 0, "the lifter is signed in");

    use decide_recovery_request::Request as Decision;
    let decide = |request: Decision| {
        admin.decide_recovery(authed(
            DecideRecoveryRequest {
                request: Some(request),
                remove_other_passkeys: false,
            },
            &admin_token,
        ))
    };
    let wrong = decide(Decision::ApproveCode("NOPE-NOPE".to_string())).await;
    assert_eq!(wrong.unwrap_err().code(), tonic::Code::NotFound);
    let approved = decide(Decision::ApproveCode(code.to_lowercase()))
        .await
        .unwrap()
        .into_inner()
        .recovery
        .unwrap();
    assert_eq!(approved.status, "approved");
    assert_eq!(approved.username, "lifter");
    assert!(db.credential_registered("cred-1").await.unwrap());
    let denied = decide(Decision::DenyRequestId("r2".to_string()))
        .await
        .unwrap()
        .into_inner()
        .recovery
        .unwrap();
    assert_eq!(denied.status, "denied");
    assert!(!db.credential_registered("cred-2").await.unwrap());
    let again = decide(Decision::DenyRequestId("r2".to_string())).await;
    assert_eq!(again.unwrap_err().code(), tonic::Code::NotFound);
}

/// Admin is keyed by user id, so it can neither be granted to a name
/// nobody holds yet nor survive the account that held it.
#[tokio::test]
async fn admin_follows_the_account_not_the_name() {
    let db = temp_db().await;
    assert!(db.grant_admin("ghost").await.unwrap().is_none());

    let (original, _) = db
        .get_or_create_user_with_auth_session("boss")
        .await
        .unwrap();
    db.grant_admin("boss").await.unwrap();
    assert!(db.is_admin(&original.id).await.unwrap());

    db.delete_user_account_and_data(&original.id).await.unwrap();
    let (squatter, _) = db
        .get_or_create_user_with_auth_session("boss")
        .await
        .unwrap();

    assert_ne!(squatter.id, original.id);
    assert!(!db.is_admin(&squatter.id).await.unwrap());
    assert!(db.list_admins().await.unwrap().is_empty());
}

/// A report is a ticket: an admin alone reads everyone's, says something on
/// one and closes it, and whoever sent it sees that on theirs.
#[tokio::test]
async fn a_ticket_is_answered_and_closed() {
    use crate::server::ServerUserService;
    use schlift::workout::v1::user_service_server::UserService;

    let db = temp_db().await;
    let mut tokens = Vec::new();
    for name in ["boss", "ann", "bob"] {
        let (_, token) = db.get_or_create_user_with_auth_session(name).await.unwrap();
        tokens.push(token);
    }
    let [boss, ann, bob] = &tokens[..] else {
        unreachable!()
    };
    db.grant_admin("boss").await.unwrap();
    let users = ServerUserService::new(db.clone());
    let admin = ServerAdminService { db: db.clone() };
    let photo = b"\xff\xd8\xff photo".to_vec();
    let id = users
        .report_bug(authed(
            ReportBugRequest {
                title: "Add a timer".into(),
                logs: "a log".into(),
                photo: photo.clone(),
                ..Default::default()
            },
            ann,
        ))
        .await
        .unwrap()
        .into_inner()
        .ticket_id;

    let answer = |token: &str, body: &str, close: bool| {
        authed(
            AnswerTicketRequest {
                ticket_id: id,
                body: body.into(),
                close,
            },
            token,
        )
    };
    let open = |token: &str, closed: bool| authed(ListTicketsRequest { closed }, token);
    assert!(admin.list_tickets(open(ann, true)).await.is_err());
    assert!(admin.answer_ticket(answer(ann, "hi", true)).await.is_err());
    let files = |token: &str| authed(GetTicketFilesRequest { ticket_id: id }, token);
    assert!(admin.get_ticket_files(files(ann)).await.is_err());

    let listed = admin.list_tickets(open(boss, false)).await.unwrap();
    let listed = listed.into_inner().tickets;
    assert_eq!(listed.len(), 1);
    assert_eq!(listed[0].username, "ann");
    assert!(listed[0].ticket.as_ref().unwrap().has_photo);
    let kept = admin.get_ticket_files(files(boss)).await.unwrap();
    assert_eq!(kept.into_inner().photo, photo);

    admin
        .answer_ticket(answer(boss, " On it. ", false))
        .await
        .unwrap();
    admin.answer_ticket(answer(boss, "", true)).await.unwrap();
    let none = admin.list_tickets(open(boss, false)).await.unwrap();
    assert!(none.into_inner().tickets.is_empty());
    let all = admin.list_tickets(open(boss, true)).await.unwrap();
    assert_eq!(all.into_inner().tickets.len(), 1);

    let mine = |token: &str| users.list_my_tickets(authed(ListMyTicketsRequest {}, token));
    let hers = mine(ann).await.unwrap().into_inner().tickets;
    assert_eq!(hers[0].id, id);
    assert!(hers[0].closed_at_ms > 0);
    assert_eq!(hers[0].replies.len(), 1);
    assert_eq!(hers[0].replies[0].body, "On it.");
    assert!(mine(bob).await.unwrap().into_inner().tickets.is_empty());

    // The photo is hers alone to see.
    let picture = |token: &str| {
        users.get_my_ticket_photo(authed(GetMyTicketPhotoRequest { ticket_id: id }, token))
    };
    assert_eq!(picture(ann).await.unwrap().into_inner().photo, photo);
    assert!(picture(bob).await.unwrap().into_inner().photo.is_empty());

    // Opened again.
    admin.answer_ticket(answer(boss, "", false)).await.unwrap();
    let hers = mine(ann).await.unwrap().into_inner().tickets;
    assert_eq!(hers[0].closed_at_ms, 0);
    let missing = AnswerTicketRequest {
        ticket_id: 999,
        ..Default::default()
    };
    assert!(admin.answer_ticket(authed(missing, boss)).await.is_err());
}

/// A quote waits until an admin accepts it; then everyone is given it, with
/// the name of whoever suggested it.
#[tokio::test]
async fn a_suggested_quote_is_decided_then_given_to_everyone() {
    use crate::server::ServerUserService;
    use schlift::workout::v1::user_service_server::UserService;

    let db = temp_db().await;
    let mut tokens = Vec::new();
    for name in ["boss", "ann", "bob"] {
        let (_, token) = db.get_or_create_user_with_auth_session(name).await.unwrap();
        tokens.push(token);
    }
    let [boss, ann, bob] = &tokens[..] else {
        unreachable!()
    };
    db.grant_admin("boss").await.unwrap();
    let users = ServerUserService::new(db.clone());
    let admin = ServerAdminService { db: db.clone() };

    let suggest = |text: &str| {
        let text = text.to_string();
        users.suggest_quote(authed(SuggestQuoteRequest { text }, ann))
    };
    assert!(suggest("  ").await.is_err());
    assert!(suggest(&"a".repeat(201)).await.is_err());
    let quote = suggest(" lift\n the  thing ").await.unwrap().into_inner();
    let quote = quote.quote.unwrap();
    assert_eq!(quote.text, "lift the thing");
    assert_eq!(quote.status(), QuoteStatus::Waiting);

    let everyones = || async {
        let listed = users.list_quotes(authed(ListQuotesRequest {}, bob)).await;
        listed.unwrap().into_inner().quotes
    };
    assert!(everyones().await.is_empty());
    let decide = |token: &str, accept: bool| {
        admin.decide_quote(authed(
            DecideQuoteRequest {
                quote_id: quote.id,
                accept,
            },
            token,
        ))
    };
    assert!(decide(ann, true).await.is_err());
    decide(boss, true).await.unwrap();
    let given = everyones().await;
    assert_eq!(given.len(), 1);
    assert_eq!(given[0].username, "ann");
    let mine = users.list_my_quotes(authed(ListMyQuotesRequest {}, ann));
    let mine = mine.await.unwrap().into_inner().quotes;
    assert_eq!(mine[0].status(), QuoteStatus::Accepted);
    decide(boss, false).await.unwrap();
    assert!(everyones().await.is_empty());

    // Three an hour.
    suggest("two").await.unwrap();
    suggest("three").await.unwrap();
    assert!(suggest("four").await.is_err());
    let list = |token: &str, decided| {
        admin.list_suggested_quotes(authed(ListSuggestedQuotesRequest { decided }, token))
    };
    assert!(list(ann, true).await.is_err());
    let left = list(boss, false).await.unwrap().into_inner().quotes;
    assert_eq!(left.len(), 2);
    let all = list(boss, true).await.unwrap().into_inner().quotes;
    assert_eq!(all.len(), 3);
}
