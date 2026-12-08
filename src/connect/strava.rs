//! Strava: signing in with Strava (OAuth, the server holding the app's
//! secret), keeping the tokens fresh, and uploading a workout as a TCX file,
//! then marking it weight training (an upload can't say so itself).

use url::Url;

use super::http::{form, multipart, Http};
use super::Sent;
use schlift_core::activity::Activity;

/// The Strava API app the server signs people in with.
#[derive(Clone)]
pub struct App {
    pub client_id: String,
    pub client_secret: String,
    /// https://www.strava.com, or a test's own server.
    pub base: Url,
}

/// What signing in gave.
pub struct Tokens {
    pub access_token: String,
    pub refresh_token: String,
    pub expires_at: i64,
    pub athlete_id: String,
    pub athlete_name: String,
}

/// How long to wait for Strava to make the activity from an upload.
const POLLS: usize = 10;
const POLL_EVERY: std::time::Duration = std::time::Duration::from_secs(2);

impl App {
    pub fn from_env() -> Option<Self> {
        let client_id = std::env::var("STRAVA_CLIENT_ID").ok()?.trim().to_string();
        let client_secret = std::env::var("STRAVA_CLIENT_SECRET")
            .ok()?
            .trim()
            .to_string();
        if client_id.is_empty() || client_secret.is_empty() {
            return None;
        }
        let base = std::env::var("STRAVA_BASE_URL")
            .ok()
            .and_then(|b| Url::parse(&b).ok())
            .unwrap_or_else(|| Url::parse("https://www.strava.com").expect("a url"));
        Some(Self {
            client_id,
            client_secret,
            base,
        })
    }

    fn at(&self, path: &str) -> Url {
        self.base.join(path).expect("a path")
    }

    /// Where the person signs in, coming back to `redirect` with `state`.
    pub fn authorize_url(&self, redirect: &str, state: &str) -> String {
        let mut url = self.at("/oauth/mobile/authorize");
        url.query_pairs_mut()
            .append_pair("client_id", &self.client_id)
            .append_pair("redirect_uri", redirect)
            .append_pair("response_type", "code")
            .append_pair("approval_prompt", "auto")
            .append_pair("scope", "activity:write,read")
            .append_pair("state", state);
        url.to_string()
    }

    /// The code Strava sent back, for tokens.
    pub async fn exchange(&self, http: &Http, code: &str) -> Result<Tokens, String> {
        let reply = http
            .request(
                http::Method::POST,
                &self.at("/oauth/token"),
                &[("content-type", "application/x-www-form-urlencoded")],
                form(&[
                    ("client_id", &self.client_id),
                    ("client_secret", &self.client_secret),
                    ("code", code),
                    ("grant_type", "authorization_code"),
                ]),
            )
            .await?;
        if !reply.ok() {
            return Err(reply.error());
        }
        let json = reply.json();
        let athlete = &json["athlete"];
        let name = [athlete["firstname"].as_str(), athlete["lastname"].as_str()]
            .into_iter()
            .flatten()
            .filter(|s| !s.is_empty())
            .collect::<Vec<_>>()
            .join(" ");
        Ok(Tokens {
            access_token: text(&json["access_token"])?,
            refresh_token: text(&json["refresh_token"])?,
            expires_at: json["expires_at"].as_i64().unwrap_or(0),
            athlete_id: athlete["id"]
                .as_i64()
                .map(|id| id.to_string())
                .unwrap_or_default(),
            athlete_name: name,
        })
    }

    /// New tokens for one run out (or about to).
    pub async fn refresh(&self, http: &Http, refresh_token: &str) -> Result<Tokens, String> {
        let reply = http
            .request(
                http::Method::POST,
                &self.at("/oauth/token"),
                &[("content-type", "application/x-www-form-urlencoded")],
                form(&[
                    ("client_id", &self.client_id),
                    ("client_secret", &self.client_secret),
                    ("refresh_token", refresh_token),
                    ("grant_type", "refresh_token"),
                ]),
            )
            .await?;
        if !reply.ok() {
            return Err(reply.error());
        }
        let json = reply.json();
        Ok(Tokens {
            access_token: text(&json["access_token"])?,
            refresh_token: text(&json["refresh_token"])?,
            expires_at: json["expires_at"].as_i64().unwrap_or(0),
            athlete_id: String::new(),
            athlete_name: String::new(),
        })
    }

    /// Schlift may no longer use the person's Strava (they disconnected).
    pub async fn deauthorize(&self, http: &Http, access_token: &str) -> Result<(), String> {
        let reply = http
            .request(
                http::Method::POST,
                &self.at("/oauth/deauthorize"),
                &[("content-type", "application/x-www-form-urlencoded")],
                form(&[("access_token", access_token)]),
            )
            .await?;
        // Already gone is gone.
        if reply.ok() || reply.status == 401 {
            Ok(())
        } else {
            Err(reply.error())
        }
    }

    /// The workout, uploaded: its activity's id there.
    pub async fn upload(
        &self,
        http: &Http,
        access_token: &str,
        activity: &Activity,
    ) -> Result<Sent, String> {
        let bearer = format!("Bearer {access_token}");
        let external_id = format!("schlift-{}", activity.workout_id);
        let tcx = activity.tcx();
        let (body, content_type) = multipart(
            &[
                ("data_type", "tcx"),
                ("name", &activity.name),
                ("description", &activity.description),
                ("external_id", &external_id),
            ],
            ("file", &activity.file_name(), tcx.as_bytes()),
        );
        let reply = http
            .request(
                http::Method::POST,
                &self.at("/api/v3/uploads"),
                &[("authorization", &bearer), ("content-type", &content_type)],
                body,
            )
            .await?;
        if reply.status == 401 {
            return Err(Sent::UNAUTHORIZED.to_string());
        }
        if !reply.ok() {
            return Err(reply.error());
        }
        let mut upload = reply.json();
        let id = upload["id"]
            .as_i64()
            .ok_or_else(|| format!("no upload id: {}", reply.error()))?;
        let status_url = self.at(&format!("/api/v3/uploads/{id}"));
        for poll in 0..=POLLS {
            if let Some(activity_id) = upload["activity_id"].as_i64() {
                self.weight_training(http, &bearer, activity_id, activity)
                    .await;
                return Ok(Sent::new(activity_id.to_string()));
            }
            if let Some(error) = upload["error"].as_str().filter(|e| !e.is_empty()) {
                // Sent before (a retry after an answer that got lost): done.
                if let Some(existing) = duplicate_of(error) {
                    return Ok(Sent::new(existing));
                }
                return Err(error.to_string());
            }
            if poll == POLLS {
                break;
            }
            tokio::time::sleep(POLL_EVERY).await;
            let reply = http
                .request(
                    http::Method::GET,
                    &status_url,
                    &[("authorization", &bearer)],
                    Vec::new(),
                )
                .await?;
            if !reply.ok() {
                return Err(reply.error());
            }
            upload = reply.json();
        }
        Err("Strava is still working on it".to_string())
    }

    /// The activity, called weight training with the workout's own name
    /// and description. Not done is no reason to send it again.
    async fn weight_training(&self, http: &Http, bearer: &str, id: i64, activity: &Activity) {
        let body = serde_json::json!({
            "sport_type": "WeightTraining",
            "name": activity.name,
            "description": activity.description,
        })
        .to_string()
        .into_bytes();
        let result = http
            .request(
                http::Method::PUT,
                &self.at(&format!("/api/v3/activities/{id}")),
                &[
                    ("authorization", bearer),
                    ("content-type", "application/json"),
                ],
                body,
            )
            .await;
        match result {
            Ok(reply) if reply.ok() => {}
            Ok(reply) => {
                tracing::warn!(id, error = %reply.error(), "Strava: not marked weight training")
            }
            Err(error) => tracing::warn!(id, %error, "Strava: not marked weight training"),
        }
    }
}

fn text(v: &serde_json::Value) -> Result<String, String> {
    v.as_str()
        .map(str::to_string)
        .ok_or_else(|| "Strava sent no token".to_string())
}

/// "... duplicate of activity 123" → "123".
fn duplicate_of(error: &str) -> Option<String> {
    let at = error.find("duplicate of")?;
    let digits: String = error[at..]
        .chars()
        .skip_while(|c| !c.is_ascii_digit())
        .take_while(char::is_ascii_digit)
        .collect();
    (!digits.is_empty()).then_some(digits)
}

#[cfg(test)]
mod tests {
    #[test]
    fn a_duplicate_is_the_activity_already_there() {
        assert_eq!(
            super::duplicate_of("file.tcx duplicate of activity 9876543"),
            Some("9876543".to_string())
        );
        assert_eq!(super::duplicate_of("Error parsing file"), None);
    }
}
