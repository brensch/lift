//! What the load test binaries share.

pub mod metrics;
pub mod training;

use tonic::transport::{Certificate, ClientTlsConfig, Endpoint};

/// A connection to `url`: plain HTTP/2 for a server on this machine or
/// through a tunnel, TLS for an `https://` one, as phones reach
/// schlift.com. `LOAD_CA` names a certificate file to trust instead of the
/// web's: a server of this machine's own, with one it made itself.
pub fn endpoint(url: &str) -> Result<Endpoint, String> {
    let endpoint = Endpoint::from_shared(url.to_string())
        .map_err(|e| e.to_string())?
        .tcp_nodelay(true)
        .http2_adaptive_window(true);
    if url.starts_with("https://") {
        let trusted = match std::env::var("LOAD_CA") {
            Ok(path) => ClientTlsConfig::new().ca_certificate(Certificate::from_pem(
                std::fs::read(&path).map_err(|e| format!("{path}: {e}"))?,
            )),
            Err(_) => ClientTlsConfig::new().with_webpki_roots(),
        };
        return endpoint.tls_config(trusted).map_err(|e| e.to_string());
    }
    Ok(endpoint)
}
