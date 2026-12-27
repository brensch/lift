fn main() -> Result<(), Box<dyn std::error::Error>> {
    tonic_prost_build::configure()
        .build_server(true)
        .build_client(true)
        // Small buffers to start (src/codec.rs): a million idle streams.
        .codec_path("crate::codec::LeanCodec")
        // The messages come from schlift-core; only the services are
        // generated here, typed against them.
        .extern_path(".workout.v1", "::schlift_core::pb")
        .compile_protos(
            &[
                "proto/workout/v1/workout.proto",
                "proto/workout/v1/group.proto",
                "proto/workout/v1/auth.proto",
                "proto/workout/v1/settings.proto",
                "proto/workout/v1/analytics.proto",
                "proto/workout/v1/account.proto",
                "proto/workout/v1/assistant.proto",
            ],
            &["proto"],
        )?;
    releases()?;
    Ok(())
}

/// The versions released, each with its notes in changes/: a list for
/// src/server/analytics/failures.rs.
fn releases() -> Result<(), Box<dyn std::error::Error>> {
    println!("cargo:rerun-if-changed=changes");
    let mut versions = Vec::new();
    for file in std::fs::read_dir("changes")? {
        let name = file?.file_name().into_string().unwrap_or_default();
        if let Some(version) = name.strip_suffix(".md").filter(|v| *v != "next") {
            versions.push(version.to_string());
        }
    }
    versions.sort();
    let out = std::path::Path::new(&std::env::var("OUT_DIR")?).join("releases.rs");
    std::fs::write(out, format!("&{versions:?}"))?;
    Ok(())
}
