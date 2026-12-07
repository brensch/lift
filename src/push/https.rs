//! One HTTPS request over HTTP/2, which Apple's push service requires
//! (Google's takes it too): to a fixed host, so no address vetting.

use std::sync::Arc;
use std::time::Duration;

use http_body_util::{BodyExt, Full};
use hyper::body::Bytes;
use url::Url;

/// How long a request may take, start to end.
const TIMEOUT: Duration = Duration::from_secs(15);

/// The most of an answer read: an error's JSON.
const MAX_BODY: usize = 64 * 1024;

/// An answer: its status and body.
pub struct Reply {
    pub status: u16,
    pub body: Vec<u8>,
}

pub struct Https {
    tls: tokio_rustls::TlsConnector,
}

impl Https {
    pub fn new() -> Self {
        use tokio_rustls::rustls;
        let roots = rustls::RootCertStore {
            roots: webpki_roots::TLS_SERVER_ROOTS.to_vec(),
        };
        let mut config = rustls::ClientConfig::builder_with_provider(Arc::new(
            rustls::crypto::aws_lc_rs::default_provider(),
        ))
        .with_safe_default_protocol_versions()
        .expect("aws-lc-rs supports the default TLS versions")
        .with_root_certificates(roots)
        .with_no_client_auth();
        config.alpn_protocols = vec![b"h2".to_vec()];
        Self {
            tls: tokio_rustls::TlsConnector::from(Arc::new(config)),
        }
    }

    /// POST `body` to `url` with `headers`.
    pub async fn post(
        &self,
        url: &Url,
        headers: &[(&str, &str)],
        body: Vec<u8>,
    ) -> Result<Reply, String> {
        tokio::time::timeout(TIMEOUT, self.send(url, headers, body))
            .await
            .map_err(|_| "timed out".to_string())?
    }

    async fn send(
        &self,
        url: &Url,
        headers: &[(&str, &str)],
        body: Vec<u8>,
    ) -> Result<Reply, String> {
        let host = url.host_str().ok_or("no host")?.to_string();
        let port = url.port_or_known_default().unwrap_or(443);
        let tcp = tokio::net::TcpStream::connect((host.as_str(), port))
            .await
            .map_err(|e| format!("connecting: {e}"))?;
        let name = tokio_rustls::rustls::pki_types::ServerName::try_from(host)
            .map_err(|e| format!("name: {e}"))?;
        let tls = self
            .tls
            .connect(name, tcp)
            .await
            .map_err(|e| format!("tls: {e}"))?;
        let (mut sender, connection) = hyper::client::conn::http2::handshake(
            hyper_util::rt::TokioExecutor::new(),
            hyper_util::rt::TokioIo::new(tls),
        )
        .await
        .map_err(|e| format!("http/2: {e}"))?;
        let driver = tokio::spawn(connection);
        let mut request = http::Request::post(url.as_str());
        for (name, value) in headers {
            request = request.header(*name, *value);
        }
        let request = request
            .header(http::header::USER_AGENT, "schlift")
            .body(Full::new(Bytes::from(body)))
            .map_err(|e| format!("request: {e}"))?;
        let result = async {
            let response = sender
                .send_request(request)
                .await
                .map_err(|e| format!("sending: {e}"))?;
            let status = response.status().as_u16();
            let mut body = response.into_body();
            let mut out = Vec::new();
            while let Some(frame) = body.frame().await {
                let frame = frame.map_err(|e| format!("reading: {e}"))?;
                if let Some(data) = frame.data_ref() {
                    if out.len() + data.len() > MAX_BODY {
                        break;
                    }
                    out.extend_from_slice(data);
                }
            }
            Ok(Reply { status, body: out })
        }
        .await;
        driver.abort();
        result
    }
}
