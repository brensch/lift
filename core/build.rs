// The proto messages (no services: the server generates those with tonic,
// pointing them at these types), what is generated over them from their
// descriptors, the frozen messages events were stored as before 26.52.3,
// and the stamp of the rules accounts fold by.

use prost::Message;
use sha2::{Digest, Sha256};
use std::path::{Path, PathBuf};

#[path = "build/traits.rs"]
mod traits;

/// What decides how an account folds and how a snapshot is written: the
/// core's sources and what they read in (programs, the template library),
/// and the protos a snapshot is made of. Their hash is `SCHLIFT_FOLD`
/// (`schlift_core::FOLD`), stamped on every snapshot: the phone and the
/// server use one only if they fold by the same rules, so a phone and
/// server built from one commit agree, and a change to any of these makes
/// every snapshot fold again (each when its account is next read).
///
/// Of the exercises (`EXERCISES`), what an account folds by: not their
/// names or texts, so rewording one refolds nobody.
///
/// Not the other protos (the sync stream's messages, the services) or the
/// lockfile: changing those leaves every snapshot good, so a release that
/// only touches them doesn't refold every account.
const FOLD_INPUTS: &[&str] = &[
    "src",
    "programs/default.json",
    "programs/muscle_groups.json",
    "programs/muscle_parts.json",
    "programs/shipped_before.json",
    "build.rs",
    "build",
    "Cargo.toml",
    "../templates",
    "../proto/workout/v1/workout.proto",
    "../proto/workout/v1/settings.proto",
    "../proto/workout/v1/snapshot.proto",
    "../proto/workout/v1/events.proto",
];

const EXERCISES: &str = "programs/exercises.json";

/// What of an exercise decides how a workout with it folds, counts and is
/// planned.
const EXERCISE_FOLDS_BY: &[&str] = &[
    "key",
    // What a variation leaves out it takes from its base.
    "variation_of",
    "trains",
    "equipment",
    "one_dumbbell",
    "measure",
    "per_side",
    "settings",
    "opener_lb",
];

/// Every proto the core compiles.
const PROTOS: &[&str] = &[
    "../proto/workout/v1/workout.proto",
    "../proto/workout/v1/group.proto",
    "../proto/workout/v1/auth.proto",
    "../proto/workout/v1/settings.proto",
    "../proto/workout/v1/analytics.proto",
    "../proto/workout/v1/account.proto",
    "../proto/workout/v1/assistant.proto",
    "../proto/workout/v1/snapshot.proto",
    "../proto/workout/v1/events.proto",
];

/// The messages events were stored as before 26.52.3, frozen
/// (`src/legacy`).
const LEGACY_PROTO: &str = "src/legacy/stored.proto";

fn hash_into(hasher: &mut Sha256, path: &Path) -> std::io::Result<()> {
    if path.is_dir() {
        let mut entries: Vec<_> = std::fs::read_dir(path)?
            .map(|e| e.map(|e| e.path()))
            .collect::<Result<_, _>>()?;
        entries.sort();
        for entry in entries {
            hash_into(hasher, &entry)?;
        }
    } else {
        hasher.update(path.to_string_lossy().as_bytes());
        hasher.update(std::fs::read(path)?);
    }
    Ok(())
}

/// The exercises as an account folds by them, as text.
fn exercises_folded_by() -> Result<String, Box<dyn std::error::Error>> {
    println!("cargo:rerun-if-changed={EXERCISES}");
    let mut all: serde_json::Value = serde_json::from_slice(&std::fs::read(EXERCISES)?)?;
    let each = all.as_array_mut().ok_or("exercises.json is a list")?;
    for exercise in each {
        if let Some(fields) = exercise.as_object_mut() {
            fields.retain(|field, _| EXERCISE_FOLDS_BY.contains(&field.as_str()));
        }
    }
    Ok(all.to_string())
}

fn fold_stamp() -> Result<String, Box<dyn std::error::Error>> {
    let mut hasher = Sha256::new();
    hasher.update(exercises_folded_by()?);
    for input in FOLD_INPUTS {
        println!("cargo:rerun-if-changed={input}");
        hash_into(&mut hasher, Path::new(input))?;
    }
    Ok(hasher.finalize()[..12]
        .iter()
        .map(|b| format!("{b:02x}"))
        .collect())
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    println!("cargo:rustc-env=SCHLIFT_FOLD={}", fold_stamp()?);
    println!("cargo:rerun-if-changed=../proto");
    println!("cargo:rerun-if-changed={LEGACY_PROTO}");
    let out = PathBuf::from(std::env::var("OUT_DIR")?);
    let descriptors = out.join("descriptors.bin");
    prost_build::Config::new()
        // Encoded in key order, so an event is the same bytes wherever it
        // is written.
        .btree_map([".workout.v1.ChangeOp.SortLift.weights"])
        .file_descriptor_set_path(&descriptors)
        .compile_protos(PROTOS, &["../proto"])?;
    let set = prost_types::FileDescriptorSet::decode(std::fs::read(&descriptors)?.as_slice())?;
    std::fs::write(
        out.join("traits.rs"),
        traits::generate(&set, ".workout.v1.Fact")?,
    )?;

    // Read from the JSON stored before 26.52.3 by the rewrite to protobuf
    // alone: as serde wrote them then, a field at its default left out.
    let legacy = out.join("legacy");
    std::fs::create_dir_all(&legacy)?;
    prost_build::Config::new()
        .out_dir(&legacy)
        .message_attribute(
            ".",
            "#[derive(serde::Serialize, serde::Deserialize)] #[serde(default)]",
        )
        .enum_attribute(".", "#[derive(serde::Serialize, serde::Deserialize)]")
        .btree_map([".workout.v1.ChangeOp.SortLift.weights"])
        .compile_protos(&[LEGACY_PROTO], &["src/legacy"])?;
    skip_defaults(&legacy.join("workout.v1.rs"))?;
    Ok(())
}

/// Every message field (not a oneof's or an enum's variants, which prost's
/// `field_attribute` would reach too) is left out of JSON at its default,
/// as serde wrote the stored events.
fn skip_defaults(path: &Path) -> std::io::Result<()> {
    let source = std::fs::read_to_string(path)?;
    let lines: Vec<&str> = source.lines().collect();
    let mut out = String::with_capacity(source.len() * 11 / 10);
    for (i, line) in lines.iter().enumerate() {
        let field = line.trim_start().starts_with("#[prost(")
            && lines[i + 1..]
                .iter()
                .find(|l| !l.trim_start().starts_with("#["))
                .is_some_and(|l| l.trim_start().starts_with("pub ") && l.contains(':'));
        if field {
            let indent = &line[..line.len() - line.trim_start().len()];
            out.push_str(indent);
            out.push_str("#[serde(skip_serializing_if = \"crate::legacy::is_default\")]\n");
        }
        out.push_str(line);
        out.push('\n');
    }
    std::fs::write(path, out)
}
