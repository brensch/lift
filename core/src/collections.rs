//! The maps the core keeps its own indexes in: the one place their hasher
//! is chosen.
//!
//! The standard library's hasher resists keys picked to collide, which costs
//! a great deal on the short string keys the core looks things up by (a
//! lift's, a muscle's) and buys nothing for an index built from the
//! account's own data. Nothing may depend on these maps' order: iterate a
//! `Vec` or a `BTreeMap` for anything shown or stored. The seed is fixed,
//! as the core has no randomness: were an order ever to leak, it would be
//! the same on every run and every device, and caught as a plain diff.

use std::collections::{HashMap, HashSet};

/// The hasher every map here uses.
pub type Hasher = foldhash::fast::FixedState;

/// A hash map for lookups by key.
pub type FastMap<K, V> = HashMap<K, V, Hasher>;

/// A hash set for membership by key.
pub type FastSet<K> = HashSet<K, Hasher>;
