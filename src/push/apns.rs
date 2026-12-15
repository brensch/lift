//! Apple's push service (APNs), straight: an HTTP/2 POST per notification,
//! signed with the team's key (a `.p8` from the developer account) as a
//! JWT, made again before it is an hour old.

use std::sync::{Arc, Mutex};

use url::Url;

use super::https::Https;
use super::jwt::{pkcs8_from_pem, Signer};
use super::{Channel, Message, SendError, Sending};

/// Apple takes a signing token for up to an hour; one is made again after this.
const TOKEN_LIFE_SECS: i64 = 50 * 60;

/// The team's key, and the token signed with it last.
pub struct Key {
    signer: Signer,
    key_id: String,
    team_id: String,
    /// The app's bundle id: what the notification is for.
    topic: String,
    token: Mutex<Option<(i64, String)>>,
}

impl Key {
    /// From `APNS_KEY_PATH`, `APNS_KEY_ID` and `APNS_TEAM_ID` (with
    /// `APNS_TOPIC`, the bundle id, com.brensch.schlift unless set); none
    /// when the key isn't given.
    pub fn from_env() -> Result<Option<Self>, String> {
        let var = |name: &str| std::env::var(name).ok().filter(|v| !v.trim().is_empty());
        let Some(path) = var("APNS_KEY_PATH") else {
            return Ok(None);
        };
        let pem = std::fs::read_to_string(&path).map_err(|e| format!("{path}: {e}"))?;
        Ok(Some(Self::new(
            &pem,
            &var("APNS_KEY_ID").ok_or("APNS_KEY_ID isn't set")?,
            &var("APNS_TEAM_ID").ok_or("APNS_TEAM_ID isn't set")?,
            &var("APNS_TOPIC").unwrap_or_else(|| "com.brensch.schlift".into()),
        )?))
    }

    pub fn new(pem: &str, key_id: &str, team_id: &str, topic: &str) -> Result<Self, String> {
        Ok(Self {
            signer: Signer::es256(&pkcs8_from_pem(pem)?)?,
            key_id: key_id.trim().into(),
            team_id: team_id.trim().into(),
            topic: topic.trim().into(),
            token: Mutex::new(None),
        })
    }

    /// The signing token, made again once it is [TOKEN_LIFE_SECS] old.
    pub fn token(&self) -> Result<String, String> {
        let now = crate::time::now_unix();
        let mut held = self.token.lock().unwrap_or_else(|p| p.into_inner());
        if let Some((at, token)) = held.as_ref() {
            if now - at < TOKEN_LIFE_SECS {
                return Ok(token.clone());
            }
        }
        let token = self.signer.sign(
            Some(&self.key_id),
            &serde_json::json!({ "iss": self.team_id, "iat": now }),
        )?;
        *held = Some((now, token.clone()));
        Ok(token)
    }
}

/// The body APNs takes: the alert and the group it replaces within (or,
/// silent, only a wake for the app), and the app's payload beside `aps`,
/// as a string, as Android has it.
pub fn payload(message: &Message) -> serde_json::Value {
    let aps = if message.silent {
        serde_json::json!({ "content-available": 1 })
    } else if message.quiet {
        serde_json::json!({
            "alert": { "title": message.title, "body": message.body },
            "interruption-level": "passive",
            "thread-id": message.group,
        })
    } else {
        serde_json::json!({
            "alert": { "title": message.title, "body": message.body },
            "sound": "default",
            "thread-id": message.group,
        })
    };
    serde_json::json!({ "aps": aps, "payload": message.payload.to_string() })
}

pub struct Apns {
    key: Arc<Key>,
    host: &'static str,
    https: Https,
}

impl Apns {
    /// Apple's service, or its development one (`sandbox`), with `key`.
    pub fn new(key: Arc<Key>, sandbox: bool) -> Self {
        Self {
            key,
            host: if sandbox {
                "api.sandbox.push.apple.com"
            } else {
                "api.push.apple.com"
            },
            https: Https::new(),
        }
    }

    async fn post(&self, device: &str, message: &Message) -> Result<(), SendError> {
        if device.is_empty() || !device.bytes().all(|b| b.is_ascii_hexdigit()) {
            return Err(SendError::Gone);
        }
        let url = Url::parse(&format!("https://{}/3/device/{device}", self.host))
            .map_err(|e| SendError::Failed(e.to_string()))?;
        let bearer = format!("bearer {}", self.key.token().map_err(SendError::Failed)?);
        let collapse: String = message.group.chars().take(64).collect();
        // A silent one is a background push: Apple wants it at priority 5,
        // and it replaces nothing.
        let (kind, priority) = if message.silent {
            ("background", "5")
        } else {
            ("alert", "10")
        };
        let mut headers = vec![
            ("authorization", bearer.as_str()),
            ("apns-topic", self.key.topic.as_str()),
            ("apns-push-type", kind),
            ("apns-priority", priority),
            ("content-type", "application/json"),
        ];
        if !message.silent {
            headers.push(("apns-collapse-id", &collapse));
        }
        let reply = self
            .https
            .post(&url, &headers, payload(message).to_string().into_bytes())
            .await
            .map_err(SendError::Failed)?;
        match reply.status {
            200 => Ok(()),
            // Unregistered: the app is gone from the phone.
            410 => Err(SendError::Gone),
            status => {
                let reason = String::from_utf8_lossy(&reply.body).to_string();
                if status == 400 && reason.contains("BadDeviceToken") {
                    return Err(SendError::Gone);
                }
                Err(SendError::Failed(format!("{status}: {reason}")))
            }
        }
    }
}

impl Channel for Apns {
    fn send<'a>(&'a self, token: &'a str, message: &'a Message) -> Sending<'a> {
        Box::pin(self.post(token, message))
    }
}
