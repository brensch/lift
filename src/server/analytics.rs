//! The page views the apps and the website send, checked and kept, and what
//! failed in the app (`failures`). The admin page that reads them is `admin`.

use super::*;
use std::time::Duration;

mod admin;
mod assistants;
mod failures;
#[cfg(test)]
mod tests;
mod training;

pub use admin::ServerAdminService;
pub use failures::watch as watch_failures;

// ── Analytics Service ──

const MAX_VIEWS_PER_BATCH: usize = 200;
const MAX_PAGE_LEN: usize = 96;
const MAX_SESSION_ID_LEN: usize = 64;
const MAX_DURATION_MS: i64 = 6 * 3600 * 1000;
/// The views one person's apps may record: far more than anyone makes (a
/// phone holds 500 at most until it has a connection), since each is kept.
/// Past it they are dropped, not refused: the app would send them again.
static VIEWS: std::sync::LazyLock<crate::rate::Limiter> =
    std::sync::LazyLock::new(|| crate::rate::Limiter::new(5_000, Duration::from_secs(10)));
/// Views whose client clock is further off than this are dropped rather than
/// filed under a day they did not happen on.
const MAX_CLOCK_SKEW_MS: i64 = 86_400 * 1000;
const MAX_VIEW_AGE_MS: i64 = 30 * 86_400 * 1000;

fn is_slug(value: &str, max_len: usize) -> bool {
    !value.is_empty()
        && value.len() <= max_len
        && value
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || matches!(c, '/' | '-' | '_' | ':' | '.'))
}

/// Keeps the views worth storing: a slug for a page, a sane clock, a bounded
/// duration. Anything else is dropped silently — this is telemetry, and a bad
/// row should never turn into a client-visible error.
fn sanitize_views(views: Vec<PageView>, now_ms: i64) -> Vec<PageView> {
    views
        .into_iter()
        .take(MAX_VIEWS_PER_BATCH)
        .filter(|v| {
            is_slug(&v.page, MAX_PAGE_LEN) && is_slug(&v.app_session_id, MAX_SESSION_ID_LEN)
        })
        .filter(|v| {
            v.seq >= 0
                && v.entered_at_ms <= now_ms + MAX_CLOCK_SKEW_MS
                && v.entered_at_ms >= now_ms - MAX_VIEW_AGE_MS
        })
        .map(|mut v| {
            v.duration_ms = v.duration_ms.clamp(0, MAX_DURATION_MS);
            v
        })
        .collect()
}

#[derive(Clone)]
pub struct ServerAnalyticsService {
    pub db: ServerDb,
}

#[tonic::async_trait]
impl AnalyticsService for ServerAnalyticsService {
    async fn record_page_views(
        &self,
        request: Request<RecordPageViewsRequest>,
    ) -> Result<Response<RecordPageViewsResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let (platform, app_version) = client_labels(&request);
        let req = request.into_inner();
        info!(rpc = "RecordPageViews", %user_id, views = req.views.len(), "request");

        let mut views = sanitize_views(req.views, now_ms());
        let allowed = VIEWS.up_to(&user_id, views.len());
        if allowed < views.len() {
            tracing::warn!(%user_id, "more page views than anyone makes: dropped");
            views.truncate(allowed);
        }
        let accepted = self
            .db
            .record_page_views(&user_id, &platform, &app_version, &views)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(RecordPageViewsResponse {
            accepted: accepted as i32,
        }))
    }

    async fn record_failures(
        &self,
        request: Request<RecordFailuresRequest>,
    ) -> Result<Response<RecordFailuresResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let (platform, app_version) = client_labels(&request);
        let req = request.into_inner();
        info!(rpc = "RecordFailures", %user_id, failures = req.failures.len(), "request");

        if !failures::known_platform(&platform) {
            return Ok(Response::new(RecordFailuresResponse { accepted: 0 }));
        }
        let now_ms = now_ms();
        let failures = failures::allowed(&user_id, failures::sanitize(req.failures, now_ms));
        let recorded = self
            .db
            .record_failures(&user_id, &platform, &app_version, &failures, now_ms)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(RecordFailuresResponse {
            accepted: recorded as i32,
        }))
    }
}
