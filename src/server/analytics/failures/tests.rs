use super::*;
use crate::server::analytics::ServerAdminService;

const NOW: i64 = 1_800_000_000_000;

async fn temp_db() -> ServerDb {
    let dir = std::env::temp_dir().join(format!("lift-failures-test-{}", Uuid::new_v4()));
    ServerDb::new_in_dir(&dir).await.unwrap()
}

fn sent(at_ms: i64) -> AppFailure {
    AppFailure {
        tag: "Notification".into(),
        message: "scheduleTimer failed".into(),
        kind: "PlatformException:invalid_sound".into(),
        count: 2,
        first_at_ms: at_ms - 1_000,
        last_at_ms: at_ms,
        log: "[WARN] Notification: scheduleTimer failed".into(),
        ..Default::default()
    }
}

fn request<T>(message: T, token: &str, version: &str) -> Request<T> {
    let mut request = Request::new(message);
    let metadata = request.metadata_mut();
    metadata.insert("x-session-token", token.parse().unwrap());
    metadata.insert("x-app-version", version.parse().unwrap());
    metadata.insert("x-platform", "android".parse().unwrap());
    request
}

async fn person(db: &ServerDb, name: &str) -> (String, String) {
    let (user, token) = db.get_or_create_user_with_auth_session(name).await.unwrap();
    (user.id, token)
}

#[test]
fn what_is_malformed_is_dropped_and_the_rest_bounded() {
    let kept = sanitize(
        vec![
            AppFailure {
                tag: "Notification @everyone".into(),
                message: "see https://x.test/`rm`".into(),
                kind: "<@123>".into(),
                file: "../../etc/passwd".into(),
                line: 7,
                count: i32::MAX,
                first_at_ms: 0,
                log: "ünï <script>\n\u{1b}[31m\0".to_string() + &"é".repeat(MAX_LOG),
                ..sent(NOW)
            },
            AppFailure {
                file: "services/quote_book.dart".into(),
                line: 52,
                ..sent(NOW)
            },
            AppFailure {
                tag: "🙃".into(),
                ..sent(NOW)
            },
            AppFailure {
                count: 0,
                ..sent(NOW)
            },
            sent(NOW + 2 * MAX_CLOCK_SKEW_MS),
            sent(5),
        ],
        NOW,
    );
    assert_eq!(kept.len(), 2);
    let odd = &kept[0];
    assert_eq!(odd.tag, "Notification  everyone");
    assert_eq!(odd.message, "see https   x.test  rm");
    assert_eq!(odd.kind, "123");
    assert_eq!((odd.file.as_str(), odd.line), ("", 0));
    assert_eq!(odd.count, MAX_COUNT);
    assert_eq!(odd.first_at_ms, NOW - MAX_VIEW_AGE_MS);
    assert!(odd.log.starts_with("ünï <script>\n[31mé"));
    assert_eq!(odd.log.chars().count(), MAX_LOG);
    assert_eq!(
        (kept[1].file.as_str(), kept[1].line),
        ("services/quote_book.dart", 52)
    );
    assert_eq!(
        sanitize(vec![sent(NOW); MAX_PER_BATCH + 9], NOW).len(),
        MAX_PER_BATCH
    );
}

#[test]
fn one_person_can_only_record_so_many() {
    let batch = || vec![sent(NOW); 200];
    assert_eq!(allowed("flood", batch()).len(), 200);
    assert_eq!(allowed("flood", batch()).len(), 100);
    assert_eq!(allowed("flood", batch()).len(), 0);
    assert_eq!(allowed("someone else", batch()).len(), 200);
}

#[tokio::test]
async fn failures_need_a_session_and_an_admin_to_read_them() {
    let db = temp_db().await;
    let err = ServerAnalyticsService { db: db.clone() }
        .record_failures(Request::new(RecordFailuresRequest::default()))
        .await
        .unwrap_err();
    assert_eq!(err.code(), tonic::Code::Unauthenticated);

    let (_, token) = person(&db, "lifter").await;
    let admin = ServerAdminService { db };
    let stats = admin
        .get_failures(request(GetFailuresRequest::default(), &token, ""))
        .await;
    assert_eq!(stats.unwrap_err().code(), tonic::Code::PermissionDenied);
    let logs = admin
        .get_failure_logs(request(GetFailureLogsRequest::default(), &token, ""))
        .await;
    assert_eq!(logs.unwrap_err().code(), tonic::Code::PermissionDenied);
}

/// From the apps to the page: people counted once however often it failed,
/// newest version first, what an older version had not marked new, and each
/// person's latest line.
#[tokio::test]
async fn an_admin_sees_who_each_version_fails_for() {
    let db = temp_db().await;
    let (_, admin) = person(&db, "boss").await;
    db.grant_admin("boss").await.unwrap();
    let (_, ann) = person(&db, "ann").await;
    let (ben_id, ben) = person(&db, "ben").await;
    let now = now_ms();
    let apps = ServerAnalyticsService { db: db.clone() };
    let send = |token: String, version: &'static str, failure: AppFailure| {
        let apps = apps.clone();
        async move {
            let failures = vec![failure];
            let response = apps
                .record_failures(request(RecordFailuresRequest { failures }, &token, version))
                .await
                .unwrap();
            assert_eq!(response.into_inner().accepted, 1);
        }
    };
    let old = AppFailure {
        message: "sync failed".into(),
        line: 10,
        file: "services/a.dart".into(),
        ..sent(now)
    };
    send(ann.clone(), "26.51.9", old.clone()).await;
    send(ann.clone(), "26.52.1", AppFailure { line: 14, ..old }).await;
    send(ann.clone(), "26.52.1", sent(now - 60_000)).await;
    let latest = AppFailure {
        log: "the latest".into(),
        ..sent(now)
    };
    send(ann.clone(), "26.52.1", latest).await;
    let late = AppFailure {
        log: "sent late".into(),
        ..sent(now - 120_000)
    };
    send(ann, "26.52.1", late).await;
    send(ben, "26.52.1", sent(now - 1)).await;

    let page = ServerAdminService { db: db.clone() };
    let read = || async {
        page.get_failures(request(GetFailuresRequest { days: 7 }, &admin, ""))
            .await
            .unwrap()
            .into_inner()
            .failures
    };
    let failures = read().await;
    let seen: Vec<_> = failures
        .iter()
        .map(|f| {
            (
                f.app_version.as_str(),
                f.message.as_str(),
                f.people,
                f.count,
                f.is_new,
            )
        })
        .collect();
    assert_eq!(
        seen,
        [
            ("26.52.1", "scheduleTimer failed", 2, 8, true),
            ("26.52.1", "sync failed", 1, 2, false),
            ("26.51.9", "sync failed", 1, 2, true),
        ]
    );
    assert_eq!(failures[0].platforms, ["android"]);
    assert_eq!(failures[0].first_at_ms, now - 121_000);
    assert_eq!(failures[0].last_at_ms, now);

    let of = GetFailureLogsRequest {
        app_version: "26.52.1".into(),
        tag: "Notification".into(),
        message: "scheduleTimer failed".into(),
        kind: "PlatformException:invalid_sound".into(),
        ..Default::default()
    };
    let logs = page
        .get_failure_logs(request(of.clone(), &admin, ""))
        .await
        .unwrap()
        .into_inner()
        .logs;
    let said: Vec<_> = logs
        .iter()
        .map(|l| (l.username.as_str(), l.count, l.log.as_str()))
        .collect();
    assert_eq!(
        said,
        [
            ("ann", 6, "the latest"),
            ("ben", 2, "[WARN] Notification: scheduleTimer failed")
        ]
    );

    // A deleted account takes its failures and their lines with it.
    db.delete_user_account_and_data(&ben_id).await.unwrap();
    assert_eq!(read().await[0].people, 1);
    assert_eq!(db.failure_logs(&of, 20).await.unwrap().len(), 1);
}

#[tokio::test]
async fn lines_go_after_a_month_and_counts_after_half_a_year() {
    let db = temp_db().await;
    let (id, _) = person(&db, "ann").await;
    for days_ago in [0, 29, 31, 200] {
        let failure = sent(NOW - days_ago * DAY_MS);
        db.record_failures(&id, "ios", "1.0.0", &[failure], NOW)
            .await
            .unwrap();
    }
    db.forget_old_failures(NOW).await.unwrap();
    let kept: Vec<(i64, bool)> =
        sqlx::query_as("SELECT epoch_day, log <> '' FROM failures ORDER BY epoch_day DESC")
            .fetch_all(&db.read_pool)
            .await
            .unwrap();
    let today = NOW.div_euclid(DAY_MS);
    assert_eq!(
        kept,
        [(today, true), (today - 29, true), (today - 31, false)]
    );
}

/// `people` people for whom `message` failed, in one version.
async fn fails(db: &ServerDb, message: &str, version: &str, people: usize, at_ms: i64) {
    for n in 0..people {
        // People of its own: one account can't have it all.
        let (id, _) = person(db, &format!("{}{n}", message.replace(' ', "_"))).await;
        let failure = AppFailure {
            message: message.into(),
            ..sent(at_ms)
        };
        db.record_failures(&id, "android", version, &[failure], at_ms)
            .await
            .unwrap();
    }
}

/// What the owner is told at `now_ms`: each message, a line for each failure.
async fn told(db: &ServerDb, now_ms: i64) -> Vec<Vec<String>> {
    let said = std::sync::Mutex::new(Vec::new());
    tell(db, now_ms, |text| {
        let lines = text.lines().map(str::to_string).collect();
        said.lock().unwrap().push(lines);
        std::future::ready(Ok(()))
    })
    .await
    .unwrap();
    said.into_inner().unwrap()
}

/// The messages' failures, by their number in `fails` calls: "more thing 1",
/// "digest: thing 2".
fn short(messages: Vec<Vec<String>>) -> Vec<Vec<String>> {
    messages
        .into_iter()
        .map(|lines| {
            let digest = lines[0].contains("in the last day");
            lines
                .iter()
                .filter(|l| l.contains("Notification: "))
                .map(|l| {
                    let what = l.split("Notification: ").nth(1).unwrap();
                    let what = what.split('`').next().unwrap();
                    let people = l.split("`: ").nth(1).unwrap().split(' ').next().unwrap();
                    let kind = match (digest, l.contains("many more")) {
                        (true, true) => "digest more",
                        (true, _) => "digest",
                        (_, true) => "more",
                        _ => "new",
                    };
                    format!("{kind} {what} {people}")
                })
                .collect()
        })
        .collect()
}

const HOUR: i64 = 3_600_000;

/// At once from three people on; everything else new in one list a day, the
/// most people first; and each only ever once, whatever version has it next.
#[tokio::test]
async fn the_owner_hears_once_of_what_is_new() {
    let db = temp_db().await;
    fails(&db, "rare", "26.52.9", 1, NOW).await;
    fails(&db, "less rare", "26.52.9", 2, NOW).await;
    fails(&db, "common", "26.52.9", 3, NOW).await;
    let (id, _) = person(&db, "ann").await;
    let offline = AppFailure {
        expected: true,
        message: "offline".into(),
        ..sent(NOW)
    };
    db.record_failures(&id, "android", "26.52.9", &[offline], NOW)
        .await
        .unwrap();
    assert_eq!(
        short(told(&db, NOW).await),
        [
            vec!["new common 3"],
            vec!["digest less rare 2", "digest rare 1"]
        ]
    );
    assert!(told(&db, NOW + 1).await.is_empty());

    // Told of, they are no news in a later version, nor in an earlier one.
    for version in ["26.52.10", "26.52.8"] {
        fails(&db, "common", version, 3, NOW + 2).await;
        fails(&db, "rare", version, 1, NOW + 2).await;
    }
    // Something else new waits for the next day's list, unless it hits more.
    fails(&db, "later", "26.52.10", 2, NOW + 2).await;
    assert!(told(&db, NOW + 23 * HOUR).await.is_empty());
    assert_eq!(
        short(told(&db, NOW + 24 * HOUR).await),
        [vec!["digest later 2"]]
    );
}

#[tokio::test]
async fn people_are_counted_over_every_version_and_the_newest_released_is_named() {
    let db = temp_db().await;
    for (name, version) in [("a", "26.52.8"), ("b", "26.52.10"), ("c", "99.0.0")] {
        let (id, _) = person(&db, name).await;
        db.record_failures(&id, "ios", version, &[sent(NOW)], NOW)
            .await
            .unwrap();
    }
    let messages = told(&db, NOW).await;
    assert!(
        messages[0][0].ends_with("3 people so far, on `ios` `26.52.10`"),
        "{messages:?}"
    );
}

#[tokio::test]
async fn the_owner_hears_when_many_more_people_are_hit() {
    let db = temp_db().await;
    fails(&db, "flaky", "1.0.0", 3, NOW - 2 * DAY_MS).await;
    told(&db, NOW - 2 * DAY_MS).await;
    fails(&db, "flaky", "1.0.0", 8, NOW).await;
    assert!(told(&db, NOW).await.is_empty(), "not three times it");
    fails(&db, "flaky", "1.0.0", 9, NOW).await;
    assert_eq!(short(told(&db, NOW + 1).await), [vec!["more flaky 9"]]);
    assert!(told(&db, NOW + 2).await.is_empty());
    fails(&db, "flaky", "1.0.0", 27, NOW).await;
    assert_eq!(short(told(&db, NOW + 3).await), [vec!["more flaky 27"]]);
}

/// A rollout: told of at one person, it is told again when it hits three.
#[tokio::test]
async fn a_failure_that_grows_a_little_each_day_is_told_at_once() {
    let db = temp_db().await;
    let mut heard = Vec::new();
    for (day, people) in (0..).zip([1, 2, 5, 12]) {
        let at_ms = NOW + day * DAY_MS;
        fails(&db, "rollout", "26.52.10", people, at_ms).await;
        heard.push(short(told(&db, at_ms).await).concat());
    }
    assert_eq!(
        heard,
        [
            vec!["digest rollout 1"],
            vec![],
            vec!["new rollout 5"],
            vec![]
        ]
    );
}

/// What a digest only said by number was told if it hit one or two people.
#[tokio::test]
async fn what_the_digest_had_no_room_for_comes_again_if_it_hit_more() {
    let recent: Vec<Recent> = (0..60)
        .map(|n| Recent {
            what: What {
                tag: "Notification".into(),
                message: format!("thing {n} failed"),
                kind: "PlatformException:invalid_sound".into(),
                file: String::new(),
            },
            app_versions: "26.52.10".into(),
            platforms: "android".into(),
            people: if n < 40 { 3 } else { 1 },
        })
        .collect();
    let told_by = messages(&recent, &[], &[], NOW);
    let [(at_once, _), (digest, text)] = &told_by[..] else {
        panic!("two messages");
    };
    assert_eq!(at_once.len(), PER_MESSAGE);
    let listed = text.matches("• ").count();
    assert!((1..35).contains(&listed));
    let of = |people: i64| digest.iter().filter(|a| a.people == people).count();
    assert_eq!((of(3), of(1)), (listed, 20));
}

/// Many more people late in a day are told of the day after, once.
#[tokio::test]
async fn a_surge_late_in_the_day_is_told_the_next() {
    let db = temp_db().await;
    let midnight = NOW.div_euclid(DAY_MS) * DAY_MS;
    fails(&db, "flaky", "1.0.0", 3, midnight - 2 * DAY_MS).await;
    told(&db, midnight - 2 * DAY_MS).await;
    // Looked for at half past eleven, and then an hour later.
    assert!(told(&db, midnight - HOUR / 2).await.is_empty());
    fails(&db, "flaky", "1.0.0", 9, midnight - HOUR / 4).await;
    fails(&db, "flaky", "1.0.0", 10, midnight + HOUR / 4).await;
    assert_eq!(
        short(told(&db, midnight + HOUR / 2).await),
        [vec!["more flaky 9"]]
    );
    for hour in 1..30 {
        assert!(told(&db, midnight + hour * HOUR).await.is_empty());
    }
}

/// With no message left, many more people are in the next day's list.
#[tokio::test]
async fn a_surge_with_no_message_left_goes_in_the_digest() {
    let db = temp_db().await;
    let midnight = NOW.div_euclid(DAY_MS) * DAY_MS;
    let sixteen = midnight + 16 * HOUR;
    for name in ["a", "b", "c", "flaky"] {
        fails(&db, name, "1.0.0", 3, midnight - 2 * DAY_MS).await;
    }
    told(&db, midnight - 2 * DAY_MS).await;
    fails(&db, "rare", "1.0.0", 1, sixteen).await;
    told(&db, sixteen).await;
    for (hour, name) in (1..).zip(["a", "b", "c"]) {
        fails(&db, name, "1.0.0", 9, sixteen).await;
        assert_eq!(told(&db, sixteen + hour * HOUR).await.len(), 1);
    }
    fails(&db, "flaky", "1.0.0", 9, sixteen).await;
    for hour in 4..24 {
        assert!(told(&db, sixteen + hour * HOUR).await.is_empty(), "{hour}");
    }
    assert_eq!(
        short(told(&db, sixteen + 24 * HOUR).await),
        [vec!["digest more flaky 9"]]
    );
    for hour in 25..40 {
        assert!(told(&db, sixteen + hour * HOUR).await.is_empty(), "{hour}");
    }
}

/// However much fails, four messages a day; and the last that isn't the
/// digest is kept for what hits many more people.
#[tokio::test]
async fn the_owner_is_never_flooded() {
    let db = temp_db().await;
    fails(&db, "flaky", "1.0.0", 1, NOW - 2 * DAY_MS).await;
    told(&db, NOW - 2 * DAY_MS).await;
    for n in 0..18 {
        fails(&db, &format!("thing {n}"), "1.0.0", 3, NOW).await;
    }
    let mut sizes = Vec::new();
    for hour in 0..12 {
        sizes.extend(told(&db, NOW + hour * HOUR).await.iter().map(Vec::len));
    }
    // Five, with where the lines are; the day's list of the rest, with the
    // line above it; and what was new after that, five of it.
    assert_eq!(sizes.len(), 2, "{sizes:?}");
    for n in 18..40 {
        fails(&db, &format!("thing {n}"), "1.0.0", 3, NOW).await;
    }
    let mut later = Vec::new();
    for hour in 1..12 {
        later.extend(told(&db, NOW + hour * HOUR).await);
    }
    assert_eq!(short(later)[0].len(), PER_MESSAGE);

    fails(&db, "flaky", "1.0.0", 6, NOW).await;
    let last = short(told(&db, NOW + 12 * HOUR).await);
    assert_eq!(last.len(), 1);
    assert_eq!(last[0][0], "more flaky 6");
    fails(&db, "flaky", "1.0.0", 30, NOW).await;
    for hour in 12..23 {
        assert!(told(&db, NOW + hour * HOUR + 1).await.is_empty());
    }
}

/// One that Discord didn't take was not told.
#[tokio::test]
async fn what_wasnt_delivered_is_told_again() {
    let db = temp_db().await;
    fails(&db, "common", "1.0.0", 3, NOW).await;
    fails(&db, "rare", "1.0.0", 1, NOW).await;
    tell(&db, NOW, |_| std::future::ready(Err("status 500".into())))
        .await
        .unwrap();
    assert!(db.failure_alerts().await.unwrap().is_empty());
    assert_eq!(
        short(told(&db, NOW + HOUR).await),
        [vec!["new common 3"], vec!["digest rare 1"]]
    );
}

/// One account adds only so many rows a day, what is expected apart from
/// the rest; what it has goes on being counted.
#[tokio::test]
async fn one_account_cant_bury_the_page() {
    let db = temp_db().await;
    let (id, _) = person(&db, "flood").await;
    let batch = |expected: bool, day: i64| -> Vec<AppFailure> {
        (0..40)
            .map(|n| AppFailure {
                message: format!("thing {n} {expected}"),
                expected,
                // Said to be of many days: they are added on one.
                ..sent(NOW - (n + day) * DAY_MS / 2)
            })
            .collect()
    };
    let record = |failures: Vec<AppFailure>, now_ms: i64| {
        let (db, id) = (db.clone(), id.clone());
        async move {
            db.record_failures(&id, "ios", "1.0.0", &failures, now_ms)
                .await
                .unwrap()
        }
    };
    assert_eq!(record(batch(false, 0), NOW).await, 20);
    assert_eq!(record(batch(true, 0), NOW).await, 20);
    assert_eq!(record(batch(false, 0), NOW + 1).await, 20, "the same ones");
    assert_eq!(record(batch(false, 40), NOW + 2).await, 0);
    assert_eq!(record(batch(false, 40), NOW + DAY_MS + 1).await, 20);
    let rows: i64 = sqlx::query_scalar("SELECT COUNT(*) FROM failures")
        .fetch_one(&db.read_pool)
        .await
        .unwrap();
    assert_eq!(rows, 60);
}

/// What a version or a platform is, only the app says.
#[tokio::test]
async fn a_version_or_platform_made_up_changes_little() {
    let db = temp_db().await;
    let (id, token) = person(&db, "ann").await;
    for version in ["99.0.0", "0.0.0", "26.52.10", "26.52.9"] {
        db.record_failures(&id, "ios", version, &[sent(NOW)], NOW)
            .await
            .unwrap();
    }
    let stats = db.failure_stats(0).await.unwrap();
    let page = failure_stats(stats, &db.failure_versions().await.unwrap());
    let seen: Vec<_> = page
        .iter()
        .map(|f| (f.app_version.as_str(), f.is_new))
        .collect();
    assert_eq!(
        seen,
        [
            ("26.52.10", false),
            // No release before it: 0.0.0 is none.
            ("26.52.9", true),
            ("99.0.0", false),
            ("0.0.0", true)
        ]
    );

    let mut odd = request(
        RecordFailuresRequest {
            failures: vec![sent(now_ms())],
        },
        &token,
        "1.0.0",
    );
    odd.metadata_mut()
        .insert("x-platform", "everyone".parse().unwrap());
    let recorded = ServerAnalyticsService { db }
        .record_failures(odd)
        .await
        .unwrap();
    assert_eq!(recorded.into_inner().accepted, 0);
}
