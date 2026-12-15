//! Google's push service (FCM), straight: its HTTP v1 API, as a service
//! account (its key file, from Google Cloud), with an OAuth token for the
//! messaging scope that the account's key signs for, kept until near its
//! end.

use url::Url;

use super::https::Https;
use super::jwt::{pkcs8_from_pem, Signer};
use super::{Channel, Message, SendError, Sending};

const SCOPE: &str = "https://www.googleapis.com/auth/firebase.messaging";

/// An access token is asked for again this long before it runs out.
const EARLY_SECS: i64 = 5 * 60;

pub struct Fcm {
    signer: Signer,
    client_email: String,
    token_uri: Url,
    send_url: Url,
    https: Https,
    /// The access token, and when it runs out (unix seconds).
    access: tokio::sync::Mutex<Option<(i64, String)>>,
    /// The project's id, for the log.
    project: String,
}

impl Fcm {
    /// From `FCM_SERVICE_ACCOUNT`, the service account's key file; none
    /// when it isn't given.
    pub fn from_env() -> Result<Option<Self>, String> {
        let Some(path) = std::env::var("FCM_SERVICE_ACCOUNT")
            .ok()
            .filter(|v| !v.trim().is_empty())
        else {
            return Ok(None);
        };
        let json = std::fs::read_to_string(&path).map_err(|e| format!("{path}: {e}"))?;
        Self::new(&json).map(Some)
    }

    pub fn new(service_account: &str) -> Result<Self, String> {
        let account: serde_json::Value =
            serde_json::from_str(service_account).map_err(|e| format!("not JSON: {e}"))?;
        let field = |name: &str| {
            account[name]
                .as_str()
                .filter(|v| !v.is_empty())
                .map(str::to_string)
                .ok_or(format!("no {name} in it"))
        };
        let project = field("project_id")?;
        let token_uri =
            field("token_uri").unwrap_or_else(|_| "https://oauth2.googleapis.com/token".into());
        Ok(Self {
            signer: Signer::rs256(&pkcs8_from_pem(&field("private_key")?)?)?,
            client_email: field("client_email")?,
            token_uri: Url::parse(&token_uri).map_err(|e| format!("token_uri: {e}"))?,
            send_url: Url::parse(&format!(
                "https://fcm.googleapis.com/v1/projects/{project}/messages:send"
            ))
            .map_err(|e| format!("project_id: {e}"))?,
            https: Https::new(),
            access: tokio::sync::Mutex::new(None),
            project,
        })
    }

    /// The access token, asked for again once it is near its end.
    async fn access_token(&self) -> Result<String, SendError> {
        let mut held = self.access.lock().await;
        let now = crate::time::now_unix();
        if let Some((until, token)) = held.as_ref() {
            if now < until - EARLY_SECS {
                return Ok(token.clone());
            }
        }
        let assertion = self
            .signer
            .sign(
                None,
                &serde_json::json!({
                    "iss": self.client_email,
                    "scope": SCOPE,
                    "aud": self.token_uri.as_str(),
                    "iat": now,
                    "exp": now + 3600,
                }),
            )
            .map_err(SendError::Failed)?;
        let form = format!(
            "grant_type=urn%3Aietf%3Aparams%3Aoauth%3Agrant-type%3Ajwt-bearer&assertion={assertion}"
        );
        let reply = self
            .https
            .post(
                &self.token_uri,
                &[("content-type", "application/x-www-form-urlencoded")],
                form.into_bytes(),
            )
            .await
            .map_err(SendError::Failed)?;
        if reply.status != 200 {
            return Err(SendError::Failed(format!(
                "access token for {}: {}: {}",
                self.project,
                reply.status,
                String::from_utf8_lossy(&reply.body)
            )));
        }
        let answer: serde_json::Value =
            serde_json::from_slice(&reply.body).map_err(|e| SendError::Failed(e.to_string()))?;
        let token = answer["access_token"]
            .as_str()
            .ok_or_else(|| SendError::Failed("no access_token".into()))?
            .to_string();
        let lasts = answer["expires_in"].as_i64().unwrap_or(3600);
        *held = Some((now + lasts, token.clone()));
        Ok(token)
    }

    async fn post(&self, device: &str, message: &Message) -> Result<(), SendError> {
        if device.is_empty() {
            return Err(SendError::Gone);
        }
        let bearer = format!("Bearer {}", self.access_token().await?);
        let reply = self
            .https
            .post(
                &self.send_url,
                &[
                    ("authorization", &bearer),
                    ("content-type", "application/json"),
                ],
                payload(device, message).to_string().into_bytes(),
            )
            .await
            .map_err(SendError::Failed)?;
        match reply.status {
            200 => Ok(()),
            // NOT_FOUND / UNREGISTERED: the app is gone from the phone.
            404 => Err(SendError::Gone),
            status => {
                let reason = String::from_utf8_lossy(&reply.body).to_string();
                if reason.contains("UNREGISTERED") {
                    return Err(SendError::Gone);
                }
                if status == 401 {
                    // The access token was refused: ask for another next time.
                    *self.access.lock().await = None;
                }
                Err(SendError::Failed(format!("{status}: {reason}")))
            }
        }
    }
}

/// The body FCM takes: the notification Android shows, in its channel and
/// replacing its group's, and the app's data.
pub fn payload(device: &str, message: &Message) -> serde_json::Value {
    let data = serde_json::json!({ "payload": message.payload.to_string() });
    if message.silent {
        // Data alone: the app's service hears it, and nothing is shown.
        return serde_json::json!({
            "message": { "token": device, "data": data, "android": { "priority": "HIGH" } }
        });
    }
    let mut notification =
        serde_json::json!({ "channel_id": message.channel, "tag": message.group });
    if message.quiet {
        // Shown low in the shade, without a sound.
        notification["notification_priority"] = "PRIORITY_LOW".into();
        notification["default_sound"] = false.into();
    }
    serde_json::json!({
        "message": {
            "token": device,
            "notification": { "title": message.title, "body": message.body },
            "data": data,
            "android": {
                "priority": if message.quiet { "NORMAL" } else { "HIGH" },
                "notification": notification,
            },
        }
    })
}

impl Channel for Fcm {
    fn send<'a>(&'a self, token: &'a str, message: &'a Message) -> Sending<'a> {
        Box::pin(self.post(token, message))
    }
}
