import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import java.util.Properties

plugins {
    id("com.android.application")
    // Kotlin is no longer applied as a plugin: AGP 9's Built-in Kotlin manages
    // it (android.builtInKotlin=true). The Flutter Gradle Plugin comes last.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
// Google's push service (FCM), for notifications the server sends
// (push/Push.kt): the app's ids in its Firebase project, from
// app/android/fcm.properties: the project's key and ids, and each
// package's app id (each package is its own app there). A package with no
// app id asks for no push token, and is sent nothing.
val fcmProperties = Properties()
val fcmPropertiesFile = rootProject.file("fcm.properties")
if (fcmPropertiesFile.exists()) {
    fcmPropertiesFile.inputStream().use { fcmProperties.load(it) }
}

// Dev channel: SCHLIFT_DEV=1 produces a side-by-side build (com.brensch.schlift.dev,
// "Schlift Dev" in the launcher) so it installs alongside the prod app. Prod
// builds leave the env unset and are byte-for-byte unaffected.
val isDevChannel = System.getenv("SCHLIFT_DEV") == "1"

val isReleaseTask = gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }
if (isReleaseTask && !keystorePropertiesFile.exists()) {
    throw GradleException(
        "Missing app/android/key.properties for release signing. " +
            "Create it before running release builds.",
    )
}

android {
    // The tap the phone and the watch share (feel/DoubleKnock.kt).
    sourceSets["main"].kotlin.directories.add("../shared-feel")

    namespace = "com.brensch.schlift"
    // A transitive AndroidX dependency (androidx.core 1.19.0) requires
    // compiling against API 37; Flutter 3.50's default is still 36.
    compileSdk = 37
    // Pinned to r28+, which aligns native libraries (the Rust core and any
    // other .so) to 16 KB pages. Flutter's default NDK is older and triggers
    // Play's "built with an older NDK, may crash on 16 KB devices" warning.
    ndkVersion = "28.2.13676358"

    buildFeatures {
        // The push ids from fcm.properties, as string resources.
        resValues = true
    }

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_21
        targetCompatibility = JavaVersion.VERSION_21
    }

    defaultConfig {
        applicationId = "com.brensch.schlift"
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = if (isDevChannel) "Schlift Dev" else "schlift"
        for (key in listOf("appIds", "apiKey", "projectId", "senderId")) {
            resValue("string", "fcm_$key", fcmProperties.getProperty(key, ""))
        }
        if (isDevChannel) {
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
        }
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                val configuredStoreFile = keystoreProperties["storeFile"] as String
                storeFile = rootProject.file(configuredStoreFile)
                storePassword = keystoreProperties["storePassword"] as String
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
            }
        }
    }

    buildTypes {
        debug {
            // `flutter run` installs a debug build. Give it its own package so
            // it sits beside the Play install instead of replacing it: Flutter
            // reacts to INSTALL_FAILED_VERSION_DOWNGRADE (debug builds carry
            // version code 1) by uninstalling whatever holds the package name.
            // Passkeys follow the package: dev.schlift.com's assetlinks.json
            // lists this one, and a local backend runs as dev.schlift.com
            // (BACKEND_DEV_ENV in the Makefile), so a debug build signs in
            // with a passkey as well as with dev login.
            applicationIdSuffix = ".debug"
            manifestPlaceholders["appLabel"] =
                if (isDevChannel) "Schlift Dev Debug" else "Schlift Debug"
        }
        // The figure's trial: full speed, over the debug app and its data.
        getByName("profile") {
            applicationIdSuffix = ".debug"
            manifestPlaceholders["appLabel"] = "Schlift Debug"
        }
        release {
            // R8 shrinks and obfuscates. The phone-watch messages keep their
            // fields by the rules in shared-proto's jar (META-INF/proguard).
            isMinifyEnabled = true
            isShrinkResources = true
            signingConfig = signingConfigs.getByName("release")
            ndk {
                debugSymbolLevel = "FULL"
            }
        }
    }
}

dependencies {
    // A transitive dependency drags in kotlin-stdlib 1.9.21 (AIKIDO-2026-550292).
    // Pin it to the Kotlin plugin's own version, past the patched 2.1.0.
    constraints {
        implementation("org.jetbrains.kotlin:kotlin-stdlib:2.4.21") {
            because("AIKIDO-2026-550292: kotlin-stdlib must be >= 2.1.0")
        }
    }
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("com.google.android.gms:play-services-wearable:19.0.0")
    // Health Connect, as the health plugin has it: the workout, its energy
    // and its heart rate in one insert (health/HealthWorkout.kt).
    implementation("androidx.health.connect:connect-client:1.2.0-alpha06")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-play-services:1.8.1")
    implementation(project(":shared-proto"))
    // Notifications the server sends, through Google's push service: the
    // messaging library alone, set up in code (push/Push.kt). No
    // google-services plugin, no Analytics.
    implementation("com.google.firebase:firebase-messaging:26.0.2")
}

flutter {
    source = "../.."
}

kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_21
    }
}
