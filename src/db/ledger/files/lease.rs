//! Leases: the one way to read the ledger's files.
//!
//! A reader asks the index which files hold what it wants, then opens
//! them; compaction points the index at a new file, then deletes the ones
//! it replaced. Between the two, a reader could hold names whose files are
//! gone. So every read of a file goes through a lease:
//!
//! - **Taking one** (`Leases::lease`) runs the index query and counts each
//!   file it names as held, both under the read side of the swap lock. The
//!   query is one statement, so the names are one state of the index: each
//!   event in exactly one of them.
//! - **Replacing files** (`Leases::replace`, compaction's) commits the new
//!   index first, then, under the write side of the swap lock, retires the
//!   files replaced: one no lease holds is deleted then, one held is
//!   deleted when its last lease drops. A query that ran before the commit
//!   has counted its files by the time the retiring takes the lock; one
//!   that runs after never names them.
//! - **Reading** is by the lease's files (`Leased`): the readers in
//!   `files` take nothing else, and only a lease makes one. A file is open
//!   only while its lease lives.
//!
//! The lock is held for an index query or a few map updates, never for a
//! file's read. After a crash nothing is held: the files replaced but not
//! yet deleted are named by no index, and are set aside at start
//! (`Ledger::reconcile`).

use std::collections::{HashMap, HashSet};
use std::future::Future;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex, MutexGuard};

use crate::db::DbResult;

/// Which of the ledger's files.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum Kind {
    /// Account events (`events/`, indexed by `event_files`).
    Events,
    /// Heart rate (`heart_rate/`, indexed by `heart_rate_files`).
    Beats,
}

impl Kind {
    fn folder(self) -> &'static str {
        match self {
            Kind::Events => "events",
            Kind::Beats => "heart_rate",
        }
    }
}

/// The ledger's files, and who is reading which.
pub struct Leases {
    root: PathBuf,
    /// Index queries that lease what they name share it; retiring the
    /// files a swap replaced takes it alone.
    swap: tokio::sync::RwLock<()>,
    held: Arc<Mutex<Held>>,
}

#[derive(Default)]
struct Held {
    /// The leases holding each file.
    count: HashMap<(Kind, String), usize>,
    /// Files the index no longer names, deleted once nothing holds them.
    retired: HashSet<(Kind, String)>,
}

/// Files held for reading: none of them is deleted while it lives.
pub struct Lease {
    held: Arc<Mutex<Held>>,
    kind: Kind,
    files: Vec<Leased>,
}

/// A file a lease holds: what the readers in `files` read.
pub struct Leased {
    pub(super) name: String,
    pub(super) path: PathBuf,
}

impl Leased {
    /// Its name, relative to its kind's folder: as the index names it.
    pub fn name(&self) -> &str {
        &self.name
    }
}

impl Lease {
    /// The files held, in the order they were named.
    pub fn files(&self) -> &[Leased] {
        &self.files
    }

    pub fn is_empty(&self) -> bool {
        self.files.is_empty()
    }
}

fn lock(held: &Mutex<Held>) -> MutexGuard<'_, Held> {
    held.lock().unwrap_or_else(|e| e.into_inner())
}

/// Delete a file nothing holds or names any more. Done under `Held`'s
/// lock, so compaction's listing never takes it for one still to merge.
fn delete(path: &Path) {
    if let Err(error) = std::fs::remove_file(path) {
        if error.kind() != std::io::ErrorKind::NotFound {
            tracing::warn!(path = %path.display(), %error, "deleting a replaced file");
        }
    }
}

impl Drop for Lease {
    fn drop(&mut self) {
        let mut held = lock(&self.held);
        for file in &self.files {
            let key = (self.kind, file.name.clone());
            let Some(count) = held.count.get_mut(&key) else {
                continue;
            };
            *count -= 1;
            if *count == 0 {
                held.count.remove(&key);
                if held.retired.remove(&key) {
                    delete(&file.path);
                }
            }
        }
    }
}

impl Leases {
    /// The files under `root` (the ledger's data folder).
    pub fn new(root: &Path) -> Self {
        Self {
            root: root.to_path_buf(),
            swap: tokio::sync::RwLock::new(()),
            held: Arc::default(),
        }
    }

    /// The folder of `kind`'s files: where they are written and listed.
    /// Reading one takes a lease.
    pub fn dir(&self, kind: Kind) -> PathBuf {
        self.root.join(kind.folder())
    }

    /// Run `query` (on the index) and hold the files `names` says it
    /// named: one state of the index, none of it deleted until the lease
    /// drops.
    pub async fn lease<T>(
        &self,
        kind: Kind,
        query: impl Future<Output = DbResult<T>>,
        names: impl FnOnce(&T) -> Vec<String>,
    ) -> DbResult<(Lease, T)> {
        let _swap = self.swap.read().await;
        let found = query.await?;
        let named = names(&found);
        Ok((self.hold(kind, named), found))
    }

    /// Of `names` (from the folder's listing), those there and not
    /// replaced, held: compaction's inputs.
    pub async fn lease_current(&self, kind: Kind, names: &[String]) -> Lease {
        let _swap = self.swap.read().await;
        let current: Vec<String> = {
            let held = lock(&self.held);
            names
                .iter()
                .filter(|n| !held.retired.contains(&(kind, (*n).clone())))
                .filter(|n| self.dir(kind).join(n).exists())
                .cloned()
                .collect()
        };
        self.hold(kind, current)
    }

    /// Every file in the folder, as `files::list` has them, but those
    /// replaced and waiting for their readers.
    pub async fn list(&self, kind: Kind) -> DbResult<Vec<String>> {
        let dir = self.dir(kind);
        let listed = tokio::task::spawn_blocking(move || super::list(&dir)).await??;
        let held = lock(&self.held);
        Ok(listed
            .into_iter()
            .filter(|n| !held.retired.contains(&(kind, n.clone())))
            .collect())
    }

    /// Commit an index that no longer names `replaced` (`commit`), then
    /// retire them: each deleted now if no lease holds it, else when the
    /// last one drops. Nothing is retired if the commit fails.
    pub async fn replace(
        &self,
        kind: Kind,
        commit: impl Future<Output = DbResult<()>>,
        replaced: &[String],
    ) -> DbResult<()> {
        commit.await?;
        let _swap = self.swap.write().await;
        let mut held = lock(&self.held);
        for name in replaced {
            let key = (kind, name.clone());
            if held.count.contains_key(&key) {
                held.retired.insert(key);
            } else {
                delete(&self.dir(kind).join(name));
            }
        }
        Ok(())
    }

    fn hold(&self, kind: Kind, names: Vec<String>) -> Lease {
        let mut seen = HashSet::new();
        let mut held = lock(&self.held);
        let files = names
            .into_iter()
            .filter(|n| seen.insert(n.clone()))
            .map(|name| {
                *held.count.entry((kind, name.clone())).or_default() += 1;
                Leased {
                    path: self.dir(kind).join(&name),
                    name,
                }
            })
            .collect();
        Lease {
            held: self.held.clone(),
            kind,
            files,
        }
    }

    /// Every file of `kind` now, held: tests that look inside the files.
    #[cfg(test)]
    pub async fn every(&self, kind: Kind) -> Lease {
        let names = self.list(kind).await.unwrap();
        self.lease_current(kind, &names).await
    }

    /// Files replaced and still held: their deletion waits.
    #[cfg(test)]
    pub fn waiting(&self) -> usize {
        lock(&self.held).retired.len()
    }
}
