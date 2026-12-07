//! The signed tokens push services take as a sender's credentials: a JWT,
//! signed ES256 (Apple) or RS256 (Google), with aws-lc-rs.

use aws_lc_rs::rand::SystemRandom;
use aws_lc_rs::signature::{
    EcdsaKeyPair, RsaKeyPair, ECDSA_P256_SHA256_FIXED_SIGNING, RSA_PKCS1_SHA256,
};
use base64::engine::general_purpose::URL_SAFE_NO_PAD;
use base64::Engine;

/// A key that signs: Apple's P-256 or Google's RSA.
pub enum Signer {
    Es256(EcdsaKeyPair),
    Rs256(RsaKeyPair),
}

/// A PEM file's private key, as its PKCS#8 DER.
pub fn pkcs8_from_pem(pem: &str) -> Result<Vec<u8>, String> {
    match rustls_pemfile::private_key(&mut pem.as_bytes()) {
        Ok(Some(rustls::pki_types::PrivateKeyDer::Pkcs8(key))) => {
            Ok(key.secret_pkcs8_der().to_vec())
        }
        Ok(Some(_)) => Err("the key isn't PKCS#8".into()),
        Ok(None) => Err("no private key in it".into()),
        Err(e) => Err(format!("reading the key: {e}")),
    }
}

impl Signer {
    pub fn es256(pkcs8: &[u8]) -> Result<Self, String> {
        EcdsaKeyPair::from_pkcs8(&ECDSA_P256_SHA256_FIXED_SIGNING, pkcs8)
            .map(Signer::Es256)
            .map_err(|e| format!("not a P-256 key: {e}"))
    }

    pub fn rs256(pkcs8: &[u8]) -> Result<Self, String> {
        RsaKeyPair::from_pkcs8(pkcs8)
            .map(Signer::Rs256)
            .map_err(|e| format!("not an RSA key: {e}"))
    }

    fn alg(&self) -> &'static str {
        match self {
            Signer::Es256(_) => "ES256",
            Signer::Rs256(_) => "RS256",
        }
    }

    /// A JWT of `claims`, its header holding `kid` if given.
    pub fn sign(&self, kid: Option<&str>, claims: &serde_json::Value) -> Result<String, String> {
        let mut header = serde_json::json!({ "alg": self.alg(), "typ": "JWT" });
        if let Some(kid) = kid {
            header["kid"] = kid.into();
        }
        let input = format!(
            "{}.{}",
            URL_SAFE_NO_PAD.encode(header.to_string()),
            URL_SAFE_NO_PAD.encode(claims.to_string())
        );
        let rng = SystemRandom::new();
        let signature = match self {
            Signer::Es256(key) => key
                .sign(&rng, input.as_bytes())
                .map_err(|_| "signing failed".to_string())?
                .as_ref()
                .to_vec(),
            Signer::Rs256(key) => {
                let mut out = vec![0; key.public_modulus_len()];
                key.sign(&RSA_PKCS1_SHA256, &rng, input.as_bytes(), &mut out)
                    .map_err(|_| "signing failed".to_string())?;
                out
            }
        };
        Ok(format!("{input}.{}", URL_SAFE_NO_PAD.encode(signature)))
    }
}
