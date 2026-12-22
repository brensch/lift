//! A limit on how often one client may do something: a burst, then one
//! each refill. For the unauthenticated calls that make rows (sign-in
//! ceremonies, assistants registering), where a limit on what is in flight
//! alone let a caller go round at line rate.

use std::collections::HashMap;
use std::sync::Mutex;
use std::time::{Duration, Instant};

/// Clients remembered at once: past it, those with a full allowance (idle a
/// while) are forgotten, and with none to forget, everyone new is refused.
const MAX_CLIENTS: usize = 100_000;

pub struct Limiter {
    burst: f64,
    refill: Duration,
    clients: Mutex<HashMap<String, (f64, Instant)>>,
}

impl Limiter {
    pub fn new(burst: u32, refill: Duration) -> Self {
        Self {
            burst: f64::from(burst),
            refill,
            clients: Mutex::new(HashMap::new()),
        }
    }

    /// Spend one of `client`'s allowance: false when it has none left.
    pub fn allow(&self, client: &str) -> bool {
        self.take(client).is_ok()
    }

    /// How long until `client` has any allowance: zero when it does now.
    /// Spends nothing.
    pub fn wait(&self, client: &str) -> Duration {
        let clients = self.clients.lock().unwrap_or_else(|e| e.into_inner());
        let left = clients
            .get(client)
            .map_or(self.burst, |entry| self.refilled(*entry));
        self.refill.mul_f64((1.0 - left).max(0.0))
    }

    /// The allowance of a client who had `left` of it `at` then, now.
    fn refilled(&self, (left, at): (f64, Instant)) -> f64 {
        (left + at.elapsed().as_secs_f64() / self.refill.as_secs_f64()).min(self.burst)
    }

    /// Spend up to `want` of `client`'s allowance: how many it had.
    pub fn up_to(&self, client: &str, want: usize) -> usize {
        (0..want).take_while(|_| self.allow(client)).count()
    }

    /// Spend one of `client`'s allowance; with none left, how long until
    /// there is one.
    pub fn take(&self, client: &str) -> Result<(), Duration> {
        let mut clients = self.clients.lock().unwrap_or_else(|e| e.into_inner());
        if clients.len() >= MAX_CLIENTS && !clients.contains_key(client) {
            clients.retain(|_, entry| self.refilled(*entry) < self.burst);
            if clients.len() >= MAX_CLIENTS {
                return Err(self.refill);
            }
        }
        let left = clients
            .get(client)
            .map_or(self.burst, |entry| self.refilled(*entry));
        if left < 1.0 {
            return Err(self.refill.mul_f64(1.0 - left));
        }
        clients.insert(client.to_string(), (left - 1.0, Instant::now()));
        Ok(())
    }
}

/// One client, from the address a request came from: an IPv6 address by
/// its /64, which one host can move freely within.
pub fn client_key(ip: &str) -> String {
    match ip.parse::<std::net::IpAddr>() {
        Ok(std::net::IpAddr::V6(v6)) => {
            let s = v6.segments();
            format!("{:x}:{:x}:{:x}:{:x}::/64", s[0], s[1], s[2], s[3])
        }
        _ => ip.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_client_gets_its_burst_then_waits() {
        let limiter = Limiter::new(3, Duration::from_secs(3600));
        assert!((0..3).all(|_| limiter.allow("a")));
        assert!(!limiter.allow("a"), "past the burst");
        assert!(limiter.allow("b"), "others have their own");
        assert_eq!(limiter.wait("b"), Duration::ZERO, "two left");
        let wait = limiter.wait("a");
        assert!(wait > Duration::from_secs(3590) && wait <= Duration::from_secs(3600));
        let wait = limiter.take("a").unwrap_err();
        assert!(wait > Duration::from_secs(3590) && wait <= Duration::from_secs(3600));
    }

    #[test]
    fn several_at_once_take_what_is_left() {
        let limiter = Limiter::new(5, Duration::from_secs(3600));
        assert_eq!(limiter.up_to("a", 3), 3);
        assert_eq!(limiter.up_to("a", 3), 2);
        assert_eq!(limiter.up_to("a", 3), 0);
    }

    #[test]
    fn an_ipv6_host_is_one_client_across_its_64() {
        assert_eq!(
            client_key("2001:db8:1:2:aaaa::1"),
            client_key("2001:db8:1:2:bbbb::9")
        );
        assert_eq!(client_key("203.0.113.7"), "203.0.113.7");
    }
}
