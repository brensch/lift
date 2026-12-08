//! intervals.icu: connected with the athlete id and API key from its
//! settings page (its API takes them as basic auth, user "API_KEY"), and a
//! workout uploaded as a TCX file, then marked weight training.

use base64::Engine;
use url::Url;

use super::http::{multipart, Http};
use super::Sent;
use schlift_core::activity::Activity;

#[derive(Clone)]
pub struct Api {
    /// https://intervals.icu, or a test's own server.
    pub base: Url,
}

impl Api {
    pub fn from_env() -> Self {
        let base = std::env::var("INTERVALS_BASE_URL")
            .ok()
            .and_then(|b| Url::parse(&b).ok())
            .unwrap_or_else(|| Url::parse("https://intervals.icu").expect("a url"));
        Self { base }
    }

    fn at(&self, path: &str) -> Url {
        self.base.join(path).expect("a path")
    }

    fn auth(key: &str) -> String {
        format!(
            "Basic {}",
            base64::engine::general_purpose::STANDARD.encode(format!("API_KEY:{key}"))
        )
    }

    /// Whether the id and key are good: the athlete's name if so.
    pub async fn check(&self, http: &Http, athlete_id: &str, key: &str) -> Result<String, String> {
        let reply = http
            .request(
                http::Method::GET,
                &self.at(&format!("/api/v1/athlete/{}", path_part(athlete_id)?)),
                &[("authorization", &Self::auth(key))],
                Vec::new(),
            )
            .await?;
        match reply.status {
            200..=299 => Ok(reply.json()["name"].as_str().unwrap_or("").to_string()),
            401 | 403 | 404 => Err("intervals.icu didn't take that athlete id and key".to_string()),
            _ => Err(reply.error()),
        }
    }

    pub async fn upload(
        &self,
        http: &Http,
        athlete_id: &str,
        key: &str,
        activity: &Activity,
    ) -> Result<Sent, String> {
        let auth = Self::auth(key);
        let mut url = self.at(&format!(
            "/api/v1/athlete/{}/activities",
            path_part(athlete_id)?
        ));
        url.query_pairs_mut()
            .append_pair("name", &activity.name)
            .append_pair("description", &activity.description)
            .append_pair("external_id", &format!("schlift-{}", activity.workout_id));
        let tcx = activity.tcx();
        let (body, content_type) = multipart(&[], ("file", &activity.file_name(), tcx.as_bytes()));
        let reply = http
            .request(
                http::Method::POST,
                &url,
                &[("authorization", &auth), ("content-type", &content_type)],
                body,
            )
            .await?;
        if reply.status == 401 || reply.status == 403 {
            return Err(Sent::UNAUTHORIZED.to_string());
        }
        if !reply.ok() {
            return Err(reply.error());
        }
        let json = reply.json();
        let id = json["id"]
            .as_str()
            .map(str::to_string)
            .or_else(|| json["id"].as_i64().map(|i| i.to_string()))
            .ok_or_else(|| format!("no activity id: {}", reply.error()))?;
        // Weight training, not "other". Not done is no reason to send again.
        let body = serde_json::json!({ "type": "WeightTraining" })
            .to_string()
            .into_bytes();
        match http
            .request(
                http::Method::PUT,
                &self.at(&format!("/api/v1/activity/{}", path_part(&id)?)),
                &[
                    ("authorization", &auth),
                    ("content-type", "application/json"),
                ],
                body,
            )
            .await
        {
            Ok(r) if r.ok() => {}
            Ok(r) => {
                tracing::warn!(%id, error = %r.error(), "intervals.icu: not marked weight training")
            }
            Err(error) => tracing::warn!(%id, %error, "intervals.icu: not marked weight training"),
        }
        Ok(Sent::new(id))
    }
}

/// An id going into a path: letters and digits only.
fn path_part(id: &str) -> Result<&str, String> {
    let id = id.trim();
    if !id.is_empty() && id.chars().all(|c| c.is_ascii_alphanumeric()) {
        Ok(id)
    } else {
        Err("that isn't an intervals.icu athlete id".to_string())
    }
}
