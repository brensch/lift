use super::*;
use crate::db::DbResult;
use std::sync::OnceLock;

/// Error for the hand-written helpers behind the RPC handlers.
///
/// tonic's `Status` is 176 bytes, so `Result<T, Status>` carries that on
/// every Ok path (clippy's `result_large_err`). Helpers return this boxed
/// form instead; `?` converts either way, so a helper can raise a `Status`
/// and a handler can propagate a `ServerError` unchanged.
#[derive(Debug)]
pub(super) struct ServerError(Box<Status>);

pub(super) type ServerResult<T> = Result<T, ServerError>;

impl From<Status> for ServerError {
    fn from(status: Status) -> Self {
        Self(Box::new(status))
    }
}

impl From<ServerError> for Status {
    fn from(error: ServerError) -> Self {
        *error.0
    }
}

/// A fault of ours: the details go to the log, never to the caller.
pub(super) fn internal_error(error: impl std::fmt::Display) -> ServerError {
    tracing::error!(%error, "internal error");
    Status::internal("internal error").into()
}

/// The trailer a refusal names its reason in.
const REASON_HEADER: &str = "x-reason";

/// A refusal the app has its own words for. The app shows nothing a server
/// wrote: `reason` picks its words (`_sayReason` in
/// app/lib/logic/say_error.dart), and `message` is for the log.
pub(super) fn refused(code: tonic::Code, reason: &'static str, message: &str) -> Status {
    let mut status = Status::new(code, message);
    status.metadata_mut().insert(
        REASON_HEADER,
        tonic::metadata::MetadataValue::from_static(reason),
    );
    status
}

/// The oldest app a server that gates versions at all lets in, whatever
/// `MIN_APP_VERSION` says: the first that sends and stores its events as
/// protobuf. An app before it speaks JSON, which this server no longer
/// reads, so a setting left lower must not let one in.
const MIN_APP_VERSION_FLOOR: &str = "26.52.3";

/// The version gate. When `MIN_APP_VERSION` is set (e.g. "1.2.0"), any
/// authed call from an app older than it (or than
/// [MIN_APP_VERSION_FLOOR]) is rejected with FAILED_PRECONDITION and the
/// sentinel message `app_update_required`, which the app renders as an
/// update prompt. An app that sends no `x-app-version` is older than every
/// version that does; the website (grpc-web) sends none and has no version
/// to be behind. Unset (a local backend, whose debug apps say 0.0.0), it
/// lets every app in.
fn check_app_version<T>(request: &Request<T>) -> ServerResult<()> {
    let Some(min) = minimum() else {
        return Ok(());
    };
    let min = min.as_str();
    // A debug build, on a local backend: those set no version.
    let built_here = request.metadata().get("x-app-version");
    if std::env::var_os("MIN_APP_VERSION").is_none() && built_here.is_some_and(|v| v == "0.0.0") {
        return Ok(());
    }
    let metadata = request.metadata();
    if too_old(metadata, min) {
        let version = metadata
            .get("x-app-version")
            .and_then(|v| v.to_str().ok())
            .unwrap_or("none");
        tracing::warn!(rpc_auth = "app_too_old", %version, %min, "rejected old app");
        return Err(Status::failed_precondition("app_update_required").into());
    }
    Ok(())
}

/// Whether the database has been switched to small muscles, whatever the
/// settings say, once [`settle_small_muscles`] has looked.
static SWITCHED: OnceLock<bool> = OnceLock::new();

/// The version the gate holds to now; none: it lets every app in.
fn minimum() -> Option<String> {
    let set = std::env::var("MIN_APP_VERSION").ok();
    held(set.as_deref(), SWITCHED.get() == Some(&true)).map(str::to_string)
}

/// The same, by `MIN_APP_VERSION` and whether the database is switched.
fn held(set: Option<&str>, switched: bool) -> Option<&str> {
    match set {
        Some(set) => Some(least(set, switched)),
        None => switched.then_some(SMALL_MUSCLES_FROM),
    }
}

/// The version the gate holds to: `MIN_APP_VERSION`, or, if that is lower,
/// the floor; once accounts count by small muscles, the first app that reads
/// them.
fn least(set: &str, switched: bool) -> &str {
    let floor = if switched {
        SMALL_MUSCLES_FROM
    } else {
        MIN_APP_VERSION_FLOOR
    };
    if version_below(set, floor) {
        floor
    } else {
        set
    }
}

/// The first app that reads a set's pace, interval and style, sets of a
/// workout kept in the programme, bands and the rest of `set_options`.
const SET_OPTIONS_FROM: &str = "26.52.4";

/// Whether every app this server lets in reads what 26.52.4 brought, so it
/// may be written: `MIN_APP_VERSION` is that or later, or unset (a local
/// backend, whose apps are built beside it).
pub fn set_options() -> bool {
    minimum().is_none_or(|min| !version_below(&min, SET_OPTIONS_FROM))
}

/// The first app that reads a change taken back (`ChangeReverted`).
const REVERT_CHANGES_FROM: &str = "26.52.5";

/// Whether every app this server lets in reads a change taken back, so one
/// may be written, as [`set_options`].
pub fn revert_changes() -> bool {
    minimum().is_none_or(|min| !version_below(&min, REVERT_CHANGES_FROM))
}

/// The first app that reads and shows an account counted by small muscles.
pub(super) const SMALL_MUSCLES_FROM: &str = "26.53.0";

/// Whether accounts count by small muscles: the database has been switched,
/// or `SMALL_MUSCLES=1` and every app this server lets in reads them, so
/// `MIN_APP_VERSION` is [`SMALL_MUSCLES_FROM`] or later (or unset: a local
/// backend, whose apps are built beside it). Nothing takes it back once it is
/// on: each account is told (`ServerDb::switch_to_small_muscles`), and an
/// older app can't read what is written in it from then on.
pub fn small_muscles() -> bool {
    let settled = SWITCHED.get().copied();
    settled.unwrap_or_else(|| asked_by_env() == Ok(true))
}

fn asked_by_env() -> Result<bool, String> {
    let var = |name| std::env::var(name).ok();
    asked(
        var("SMALL_MUSCLES").as_deref(),
        var("MIN_APP_VERSION").as_deref(),
    )
}

/// Whether these settings ask for small muscles, or why they can't.
fn asked(set: Option<&str>, min: Option<&str>) -> Result<bool, String> {
    if set != Some("1") {
        return Ok(false);
    }
    match min {
        Some(min) if version_below(min, SMALL_MUSCLES_FROM) => Err(format!(
            "MIN_APP_VERSION lets in {min}, and the first app that reads small muscles is \
             {SMALL_MUSCLES_FROM}"
        )),
        _ => Ok(true),
    }
}

/// Before the server answers anyone: whether it is switched, by its settings
/// or by having been before, from then on.
pub async fn settle_small_muscles(db: &ServerDb) -> DbResult<()> {
    let switched = settled(db, asked_by_env()).await?;
    SWITCHED.get_or_init(|| switched);
    Ok(())
}

/// Whether `db` is switched, when its settings ask for `asked`. Once it has
/// been, it is, and settings that say otherwise are said to be wrong.
async fn settled(db: &ServerDb, asked: Result<bool, String>) -> DbResult<bool> {
    let kept = db.small_muscles_kept().await?;
    let on = kept || asked == Ok(true);
    match asked {
        Ok(true) => {
            if let Err(error) = db.keep_small_muscles().await {
                // Not to be undone by the next start, or not done.
                tracing::error!(%error, "SMALL_MUSCLES stays off: the database can't keep it");
                return Ok(kept);
            }
        }
        Ok(false) if kept => tracing::error!(
            "SMALL_MUSCLES isn't 1, but this database was switched, which can't be taken back: \
             accounts go on counting by small muscles, and no app from before \
             {SMALL_MUSCLES_FROM} is let in"
        ),
        Err(why) if kept => tracing::error!(
            "{why}. This database was switched, so it stays on, and no older app is let in"
        ),
        Err(why) => tracing::error!("SMALL_MUSCLES stays off: {why}"),
        Ok(false) => {}
    }
    Ok(on)
}

/// Whether the caller is an app older than `min`.
fn too_old(metadata: &tonic::metadata::MetadataMap, min: &str) -> bool {
    let header = |name: &str| metadata.get(name).and_then(|v| v.to_str().ok());
    match header("x-app-version") {
        Some(version) => version_below(version, min),
        None => metadata.get("x-grpc-web").is_none() && header("x-platform") != Some("web"),
    }
}

/// Dotted-numeric comparison: "1.9.2" < "1.10.0". Each part is its leading
/// digits, so a dev build's "26.51.5-dev" is 26.51.5; a part with none
/// reads as 0, so a garbage header never locks anyone out.
pub(super) fn version_below(version: &str, min: &str) -> bool {
    let parse = |s: &str| -> Vec<u64> {
        s.split('.')
            .map(|part| {
                let part = part.trim();
                let digits = part
                    .find(|c: char| !c.is_ascii_digit())
                    .unwrap_or(part.len());
                part[..digits].parse::<u64>().unwrap_or(0)
            })
            .collect()
    };
    let (v, m) = (parse(version), parse(min));
    for i in 0..v.len().max(m.len()) {
        let a = v.get(i).copied().unwrap_or(0);
        let b = m.get(i).copied().unwrap_or(0);
        if a != b {
            return a < b;
        }
    }
    false
}

/// The caller's session token, as sent.
pub(super) fn session_token<T>(request: &Request<T>) -> Option<&str> {
    request
        .metadata()
        .get("x-session-token")
        .and_then(|v| v.to_str().ok())
}

pub(super) async fn authed_user_id<T>(request: &Request<T>, db: &ServerDb) -> ServerResult<String> {
    Ok(authed_login(request, db).await?.0)
}

/// The same, with when the caller's login expires (Unix seconds): a stream
/// opened on it needs no other check until then, or until told it ended.
pub(super) async fn authed_login<T>(
    request: &Request<T>,
    db: &ServerDb,
) -> ServerResult<(String, i64)> {
    check_app_version(request)?;
    let token = session_token(request).ok_or_else(|| {
        tracing::warn!(rpc_auth = "missing_token", "auth failed: no session token");
        Status::unauthenticated("Missing session token")
    })?;
    db.validate_auth_session_until(token)
        .await
        .map_err(internal_error)?
        .ok_or_else(|| {
            tracing::warn!(
                rpc_auth = "invalid_token",
                "auth failed: invalid session token"
            );
            Status::unauthenticated("Invalid session token").into()
        })
}

/// How recently the person must have proved a passkey for a sensitive action.
/// The app re-runs the passkey ceremony (which mints a fresh login) right
/// before adding a passkey or deleting the account, so this only has to cover
/// the moment between that and the call.
const STEP_UP_SECONDS: i64 = 5 * 60;

/// The user, but only when their login was minted recently — a step-up for the
/// sensitive actions (adding a passkey, deleting the account). A held session
/// token alone is not enough; the app re-proves the passkey first. A valid but
/// stale login returns `failed_precondition` so the app knows to re-prove,
/// told apart from an outright-invalid token (`unauthenticated`).
pub(super) async fn authed_fresh_user_id<T>(
    request: &Request<T>,
    db: &ServerDb,
) -> ServerResult<String> {
    check_app_version(request)?;
    let token = session_token(request).ok_or_else(|| {
        tracing::warn!(rpc_auth = "missing_token", "auth failed: no session token");
        Status::unauthenticated("Missing session token")
    })?;
    let (user_id, created_at) = db
        .login_user_and_created(token)
        .await
        .map_err(internal_error)?
        .ok_or_else(|| Status::unauthenticated("Invalid session token"))?;
    if now_unix() - created_at > STEP_UP_SECONDS {
        tracing::info!(rpc_auth = "stale_for_step_up", %user_id, "step-up needed");
        return Err(Status::failed_precondition("Reauthenticate to continue").into());
    }
    Ok(user_id)
}

/// The admin gate. Like `authed_user_id` this is not middleware: every admin
/// handler calls it at the top. Being an admin is on the user's row
/// (`users.admin_since`), so a re-registered username never inherits it.
pub(super) async fn authed_admin_id<T>(
    request: &Request<T>,
    db: &ServerDb,
) -> ServerResult<String> {
    let user_id = authed_user_id(request, db).await?;
    if !db.is_admin(&user_id).await.map_err(internal_error)? {
        tracing::warn!(rpc_auth = "not_admin", %user_id, "admin call from a non-admin");
        return Err(Status::permission_denied("admin only").into());
    }
    Ok(user_id)
}

/// (platform, app_version) as the client describes itself. For analytics
/// and achievements only — never trusted for more. Bounded and restricted to a tame
/// charset because the auth RPCs store them from unauthenticated callers.
pub(super) fn client_labels<T>(request: &Request<T>) -> (String, String) {
    let header = |name: &str| -> String {
        request
            .metadata()
            .get(name)
            .and_then(|v| v.to_str().ok())
            .unwrap_or("")
            .chars()
            .filter(|c| c.is_ascii_alphanumeric() || matches!(c, '.' | '-' | '_' | '+'))
            .take(32)
            .collect()
    };
    let mut platform = header("x-platform");
    if platform.is_empty() && request.metadata().get("x-grpc-web").is_some() {
        platform = "web".to_string();
    }
    (platform, header("x-app-version"))
}

/// Answer a read from the user's account, through the core.
pub(super) async fn read_api<R: Send + 'static>(
    db: &ServerDb,
    user_id: &str,
    read: impl FnOnce(View) -> R + Send + 'static,
) -> ServerResult<R> {
    db.read_account(user_id, |account| {
        read(View::new(account, crate::time::now_ms()))
    })
    .await
    .map_err(internal_error)
}

pub(super) fn core_status(error: CoreError) -> Status {
    match error {
        CoreError::InvalidArgument(m) => Status::invalid_argument(m),
        CoreError::NotFound(m) => Status::not_found(m),
        CoreError::FailedPrecondition(m) => Status::failed_precondition(m),
    }
}

/// A user as someone else sees them: their body weight is theirs alone.
pub(super) fn as_seen_by_others(mut user: User) -> User {
    user.body_weight_kg = 0.0;
    user.body_weight_set_at_ms = 0;
    user
}

#[cfg(test)]
mod version_gate_tests {
    use super::*;
    use tonic::metadata::MetadataMap;

    fn with(headers: &[(&'static str, &'static str)]) -> MetadataMap {
        let mut metadata = MetadataMap::new();
        for (name, value) in headers {
            metadata.insert(*name, value.parse().unwrap());
        }
        metadata
    }

    /// An app below the minimum is turned away, and so is one that sends
    /// no version; the website sends none and is let through.
    #[test]
    fn an_app_without_a_version_is_too_old_and_the_website_is_not() {
        assert!(too_old(&with(&[("x-app-version", "0.26.0")]), "1.0.0"));
        assert!(!too_old(&with(&[("x-app-version", "1.0.0")]), "1.0.0"));
        assert!(!too_old(&with(&[("x-app-version", "1.10.0")]), "1.9.2"));
        assert!(too_old(&with(&[("x-platform", "android")]), "1.0.0"));
        assert!(too_old(&with(&[]), "1.0.0"));
        assert!(!too_old(&with(&[("x-platform", "web")]), "1.0.0"));
        assert!(!too_old(&with(&[("x-grpc-web", "1")]), "1.0.0"));
    }

    /// Counting by small muscles writes what an older app can't read: the
    /// setting does nothing while one is let in, and production's file never
    /// asks for it.
    #[test]
    fn small_muscles_wait_for_the_apps_that_have_them() {
        let from = SMALL_MUSCLES_FROM;
        assert_eq!(asked(Some("1"), Some(from)), Ok(true));
        assert_eq!(asked(Some("1"), Some("99.1.0")), Ok(true));
        assert_eq!(asked(Some("1"), None), Ok(true));
        for min in ["26.52.12", "1.0.0", ""] {
            assert!(asked(Some("1"), Some(min)).is_err(), "{min}");
        }
        for off in [None, Some(""), Some("0")] {
            assert_eq!(asked(off, Some(from)), Ok(false));
        }
        let production = include_str!("../../deploy/servers/production/schlift.env");
        let set = |name: &str| {
            let mut lines = production.lines();
            lines.find_map(|line| line.strip_prefix(name)?.strip_prefix('='))
        };
        let min = set("MIN_APP_VERSION");
        assert!(min.is_some());
        asked(set("SMALL_MUSCLES"), min).expect("production's settings agree");
    }

    /// `SMALL_MUSCLES_FROM` is the release that has them: once it is filed,
    /// its notes say so, and no release before it does. Those after it say
    /// what they like.
    #[test]
    fn small_muscles_are_from_the_release_that_has_them() {
        let changes = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("changes");
        let mut filed = Vec::new();
        for file in std::fs::read_dir(changes).unwrap() {
            let path = file.unwrap().path();
            let version = path.file_stem().unwrap().to_str().unwrap().to_string();
            if version.starts_with(|c: char| c.is_ascii_digit()) {
                filed.push((version, std::fs::read_to_string(&path).unwrap()));
            }
        }
        assert!(filed.len() > 10, "{}", filed.len());
        assert_eq!(wrongly_from(&filed), None);
        // As it will be: the release out, and others after it.
        let notes = |version: &str, notes: &str| (version.to_string(), notes.to_string());
        let has = notes(SMALL_MUSCLES_FROM, "- Pick from 1000 exercises.");
        let after = notes("99.1.0", "- Rests ring louder.");
        filed.retain(|(version, _)| version != SMALL_MUSCLES_FROM);
        filed.push(after.clone());
        filed.push(has);
        assert_eq!(wrongly_from(&filed), None);
        let without = notes(SMALL_MUSCLES_FROM, "- Rests ring louder.");
        assert!(wrongly_from(&[without, after]).is_some());
        assert!(wrongly_from(&[notes("26.52.13", "- 1000 exercises.")]).is_some());
    }

    /// What is wrong with [`SMALL_MUSCLES_FROM`] by the releases `filed`, each
    /// with its notes.
    fn wrongly_from(filed: &[(String, String)]) -> Option<String> {
        let has = |notes: &str| notes.contains("1000 exercises");
        filed.iter().find_map(|(version, notes)| {
            if version == SMALL_MUSCLES_FROM && !has(notes) {
                return Some(format!("{version} is out without them"));
            }
            (version_below(version, SMALL_MUSCLES_FROM) && has(notes))
                .then(|| format!("{version} has them already"))
        })
    }

    /// Once the database was switched it is for good: settings that say
    /// otherwise, or a minimum lowered, let no older app in to accounts it
    /// can't read.
    #[tokio::test]
    async fn a_switched_database_stays_switched_whatever_the_settings_say() {
        let dir = std::env::temp_dir().join(format!("lift-switched-{}", Uuid::new_v4()));
        let db = ServerDb::new_in_dir(&dir).await.unwrap();
        let old = Some("26.52.12");
        assert!(!settled(&db, asked(None, old)).await.unwrap());
        assert!(!settled(&db, asked(Some("1"), old)).await.unwrap());
        assert!(!db.small_muscles_kept().await.unwrap());
        assert!(settled(&db, asked(Some("1"), Some(SMALL_MUSCLES_FROM)))
            .await
            .unwrap());
        for back in [
            asked(Some("0"), old),
            asked(None, None),
            asked(Some("1"), old),
        ] {
            assert!(settled(&db, back).await.unwrap());
        }
        for set in [old, Some("1.0.0"), Some(""), None] {
            assert_eq!(held(set, true), Some(SMALL_MUSCLES_FROM), "{set:?}");
        }
        assert_eq!(held(Some("99.1.0"), true), Some("99.1.0"));
        assert_eq!(held(old, false), old);
        assert_eq!(held(None, false), None);
    }

    /// A setting lower than the floor is the floor; one higher stands.
    #[test]
    fn the_gate_never_lets_in_an_app_before_protobuf_events() {
        assert_eq!(least("26.52.2", false), "26.52.3");
        assert_eq!(least("1.0.0", false), "26.52.3");
        assert_eq!(least("26.52.3", false), "26.52.3");
        assert_eq!(least("27.1.0", false), "27.1.0");
    }

    #[test]
    fn dotted_numeric_comparison() {
        assert!(version_below("1.9.2", "1.10.0"));
        assert!(version_below("0.9", "1.0.0"));
        assert!(!version_below("1.10.0", "1.10.0"));
        assert!(!version_below("2.0", "1.10.0"));
        // Garbage never locks anyone out below a real minimum of 0.
        assert!(!version_below("abc", "0.0.0"));
        // A dev build's suffix is not part of its number.
        assert!(!version_below("26.51.5-dev", "26.51.5"));
        assert!(version_below("26.51.4-dev", "26.51.5"));
    }
}
