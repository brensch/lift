use crate::db::ServerDb;
use crate::time::{now_ms, now_unix};
use schlift::workout::v1::admin_service_server::AdminService;
use schlift::workout::v1::analytics_service_server::AnalyticsService;
use schlift::workout::v1::assistant_service_server::AssistantService;
use schlift::workout::v1::auth_service_server::AuthService;
use schlift::workout::v1::multiplayer_service_server::MultiplayerService;
use schlift::workout::v1::settings_service_server::SettingsService;
use schlift::workout::v1::sync_service_server::SyncService;
use schlift::workout::v1::user_service_server::UserService;
use schlift::workout::v1::workout_service_server::WorkoutService;
use schlift::workout::v1::*;
use schlift_core::account::CoreError;
use schlift_core::api::View;
use std::pin::Pin;
use tonic::{Request, Response, Status};
use tracing::info;
use uuid::Uuid;

mod analytics;
mod assistant;
mod auth;
mod gym_bros;
#[cfg(test)]
mod gym_bros_tests;
mod multiplayer;
#[cfg(test)]
mod multiplayer_tests;
mod settings;
mod support;
mod sync;
#[cfg(test)]
mod sync_tests;
mod user;
mod workout;

pub use analytics::{watch_failures, ServerAdminService, ServerAnalyticsService};
pub use assistant::ServerAssistantService;
pub use auth::ServerAuthService;
pub use multiplayer::ServerMultiplayerService;
pub use settings::ServerSettingsService;
pub use support::{revert_changes, set_options, settle_small_muscles, small_muscles};
pub use sync::ServerSyncService;
pub use user::ServerUserService;
pub use workout::ServerWorkoutService;

#[cfg(test)]
use multiplayer::current_session;
use multiplayer::{join_requests, session_view};
use support::{
    as_seen_by_others, authed_admin_id, authed_fresh_user_id, authed_login, authed_user_id,
    client_labels, core_status, internal_error, read_api, refused, session_token, ServerResult,
};
