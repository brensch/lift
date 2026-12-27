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
        db.record_failures(&id, "ios", "1.0.0", &[failure])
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
        let (id, _) = person(db, &format!("lifter{n}")).await;
        let failure = AppFailure {
            message: message.into(),
            ..sent(at_ms)
        };
        db.record_failures(&id, "android", version, &[failure])
            .await
            .unwrap();
    }
}

fn told((failing, _): (Vec<Failing>, bool)) -> Vec<(bool, String, i64)> {
    failing
        .into_iter()
        .map(|f| (f.more, f.what, f.people))
        .collect()
}

#[tokio::test]
async fn the_owner_hears_once_of_what_is_new_in_a_version() {
    let db = temp_db().await;
    fails(&db, "old", "1.0.0", 1, NOW - DAY_MS).await;
    let (id, _) = person(&db, "lifter0").await;
    let offline = AppFailure {
        expected: true,
        ..sent(NOW)
    };
    db.record_failures(&id, "android", "1.0.0", &[offline])
        .await
        .unwrap();
    let new = |message: &str, people| (false, format!("Notification: {message}"), people);
    assert_eq!(told(tell(&db, NOW).await.unwrap()), [new("old", 1)]);
    assert_eq!(told(tell(&db, NOW + 1).await.unwrap()), []);

    // In the next version: the old one is known, the others aren't; the one
    // that hits more people is said first.
    fails(&db, "old", "1.1.0", 1, NOW + 2).await;
    fails(&db, "rare", "1.1.0", 1, NOW + 2).await;
    fails(&db, "common", "1.1.0", 3, NOW + 2).await;
    assert_eq!(
        told(tell(&db, NOW + 3).await.unwrap()),
        [new("common", 3), new("rare", 1)]
    );
}

#[tokio::test]
async fn the_owner_hears_when_many_more_people_are_hit() {
    let db = temp_db().await;
    fails(&db, "flaky", "1.0.0", 3, NOW - 2 * DAY_MS).await;
    tell(&db, NOW - 2 * DAY_MS).await.unwrap();
    fails(&db, "flaky", "1.0.0", 8, NOW).await;
    assert_eq!(
        told(tell(&db, NOW).await.unwrap()),
        [],
        "not three times it"
    );
    fails(&db, "flaky", "1.0.0", 9, NOW).await;
    let more = |people| (true, "Notification: flaky".to_string(), people);
    assert_eq!(told(tell(&db, NOW + 1).await.unwrap()), [more(9)]);
    assert_eq!(told(tell(&db, NOW + 2).await.unwrap()), []);
    fails(&db, "flaky", "1.0.0", 27, NOW).await;
    assert_eq!(told(tell(&db, NOW + 3).await.unwrap()), [more(27)]);
}

/// However much fails, a few messages a day, the last of them saying so;
/// what there was no room for comes when there is.
#[tokio::test]
async fn the_owner_is_never_flooded() {
    let db = temp_db().await;
    let (id, _) = person(&db, "lifter").await;
    let failures: Vec<AppFailure> = (0..30)
        .map(|n| AppFailure {
            message: format!("thing {n} failed"),
            ..sent(NOW)
        })
        .collect();
    db.record_failures(&id, "ios", "1.0.0", &failures)
        .await
        .unwrap();
    let mut sizes = Vec::new();
    for hour in 0..12 {
        let (failing, last) = tell(&db, NOW + hour * 3_600_000).await.unwrap();
        if !failing.is_empty() {
            assert_eq!(last, sizes.len() + 1 == MAX_MESSAGES);
            sizes.push(failing.len());
        }
    }
    assert_eq!(sizes, [MAX_PER_MESSAGE; MAX_MESSAGES]);
    let (failing, _) = tell(&db, NOW + DAY_MS + 1).await.unwrap();
    assert_eq!(failing.len(), MAX_PER_MESSAGE);
}
