// The messages the phone and the watch exchange, as Java: generated on every
// build from proto/ at the root of the repo, never committed. Only
// wearable.proto and what it imports.
plugins {
    `java-library`
    id("com.google.protobuf")
}

val protobufVersion = "4.30.2"

dependencies {
    api("com.google.protobuf:protobuf-javalite:$protobufVersion")
}

java {
    sourceCompatibility = JavaVersion.VERSION_21
    targetCompatibility = JavaVersion.VERSION_21
}

sourceSets {
    main {
        proto {
            srcDir("../../../proto")
            // Replaces the plugin's own "**/*.proto"; include() would add to it.
            setIncludes(listOf("wearable", "workout", "settings").map { "workout/v1/$it.proto" })
        }
    }
}

protobuf {
    protoc {
        artifact = "com.google.protobuf:protoc:$protobufVersion"
    }
    generateProtoTasks {
        all().configureEach {
            builtins.named("java") { option("lite") }
        }
    }
}

// The jar would carry the .proto files into the apps.
tasks.processResources {
    exclude("**/*.proto")
}
