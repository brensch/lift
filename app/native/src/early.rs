//! The account opened while the app starts, before Dart is up to ask.
//!
//! Opening an account (reading its file and folding it) takes a few tens of
//! milliseconds, and the app's Dart starts a couple of hundred in, after the
//! engine has booted. So the platform starts the open as the app's process
//! starts ([start]), on a thread of its own, from the note the last open
//! left ([remember]); Dart's open then takes it ([take]) rather than doing
//! the work again. A note that names another account, or a file that won't
//! open, costs nothing but the try: Dart's open goes on as it would have.

use std::fs;
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::thread::{self, JoinHandle};

use crate::store::{Store, StoreResult};

/// The note's name, beside the account files.
const NOTE: &str = "last";

struct Opening {
    path: PathBuf,
    user_id: String,
    opened: JoinHandle<StoreResult<Store>>,
}

static OPENING: Mutex<Option<Opening>> = Mutex::new(None);

/// Note `path` as `user_id`'s account, for the next start. Written only
/// when it changed.
pub fn remember(path: &Path, user_id: &str) {
    let Some(dir) = path.parent().filter(|d| !d.as_os_str().is_empty()) else {
        return;
    };
    let note = format!("{user_id}\n{}", path.display());
    let at = dir.join(NOTE);
    if fs::read_to_string(&at).is_ok_and(|held| held == note) {
        return;
    }
    // Best-effort: without the note the next start just opens later.
    let _ = fs::write(at, note);
}

/// Start opening the account the note in `dir` names, if there is one.
pub fn start(dir: &Path) {
    let Ok(note) = fs::read_to_string(dir.join(NOTE)) else {
        return;
    };
    let Some((user_id, path)) = note.split_once('\n') else {
        return;
    };
    let (user_id, path) = (user_id.to_string(), PathBuf::from(path));
    let Ok(mut opening) = OPENING.lock() else {
        return;
    };
    if opening.is_some() {
        return;
    }
    let (at, whose) = (path.clone(), user_id.clone());
    let Ok(opened) = thread::Builder::new()
        .name("early-open".into())
        .spawn(move || Store::open(&at, &whose, ""))
    else {
        return;
    };
    *opening = Some(Opening {
        path,
        user_id,
        opened,
    });
}

/// The account at `path` for `user_id`, if [start] opened it (waiting for
/// it to finish). Anything else it opened is dropped.
pub fn take(path: &Path, user_id: &str) -> Option<Store> {
    let opening = OPENING.lock().ok()?.take()?;
    let opened = opening.opened.join().ok()?.ok()?;
    (opening.path == path && opening.user_id == user_id).then_some(opened)
}

#[cfg(target_os = "android")]
mod android {
    use jni::objects::{JClass, JString};
    use jni::JNIEnv;

    /// `EarlyOpen.start(dir)` in the app's Android code.
    #[no_mangle]
    pub extern "system" fn Java_com_brensch_schlift_EarlyOpen_start(
        mut env: JNIEnv,
        _class: JClass,
        dir: JString,
    ) {
        if let Ok(dir) = env.get_string(&dir) {
            super::start(std::path::Path::new(&String::from(dir)));
        }
    }
}

/// The same for the app's iOS code: `schlift_early_open(dir)`.
///
/// # Safety
///
/// `dir` is a NUL-terminated string, or null.
#[cfg(not(target_os = "android"))]
#[no_mangle]
pub unsafe extern "C" fn schlift_early_open(dir: *const std::ffi::c_char) {
    if dir.is_null() {
        return;
    }
    // SAFETY: the caller hands a NUL-terminated string.
    let dir = unsafe { std::ffi::CStr::from_ptr(dir) };
    if let Ok(dir) = dir.to_str() {
        start(Path::new(dir));
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn opens_what_the_last_open_noted() {
        let dir = std::env::temp_dir().join(format!("early-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let path = dir.join("u1.sqlite");
        drop(Store::open(&path, "u1", "Sam").unwrap());
        remember(&path, "u1");

        start(&dir);
        assert!(
            take(&path, "u2").is_none(),
            "another account's isn't handed over"
        );
        start(&dir);
        assert!(take(&path, "u1").is_some());
        assert!(take(&path, "u1").is_none(), "handed over once");
        fs::remove_dir_all(dir).unwrap();
    }
}
