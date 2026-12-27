import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import java.util.Properties

plugins {
    id("com.android.application")
    // AGP 9 Built-in Kotlin manages Kotlin; only the Compose compiler plugin
    // is still applied explicitly.
    id("org.jetbrains.kotlin.plugin.compose")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}
val isReleaseTask = gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }
if (isReleaseTask && !keystorePropertiesFile.exists()) {
    throw GradleException(
        "Missing app/android/key.properties for release signing. " +
            "Create it before running release builds.",
    )
}

val localProperties = Properties()
val localPropertiesFile = rootProject.file("local.properties")
if (localPropertiesFile.exists()) {
    localPropertiesFile.inputStream().use { localProperties.load(it) }
}
val baseVersionCode = localProperties.getProperty("flutter.versionCode")?.toIntOrNull() ?: 1
val wearVersionCode = (baseVersionCode * 1000) + 1
val wearVersionName = localProperties.getProperty("flutter.versionName") ?: "1.0.0"

android {
    // The tap the phone and the watch share (feel/DoubleKnock.kt).
    sourceSets["main"].kotlin.directories.add("../shared-feel")

    namespace = "com.brensch.schlift.wear"
    compileSdk = 37
    // Match the phone module: r28+ aligns any bundled native library to 16 KB
    // pages, so the watch build never trips Play's 16 KB-device warning.
    ndkVersion = "28.2.13676358"

    defaultConfig {
        applicationId = "com.brensch.schlift"
        minSdk = 30
        targetSdk = 36
        versionCode = wearVersionCode
        versionName = wearVersionName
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
        // Side by side with the store build, and paired with the phone's
        // debug build (com.brensch.schlift.debug): the Data Layer only joins
        // apps with the same id and signing key.
        debug {
            applicationIdSuffix = ".debug"
        }
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            signingConfig = signingConfigs.getByName("release")
            ndk {
                debugSymbolLevel = "FULL"
            }
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_21
        targetCompatibility = JavaVersion.VERSION_21
    }

    buildFeatures {
        compose = true
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
            // The protobuf library's own sources: its lite runtime reads none.
            excludes += "google/protobuf/*.proto"
        }
    }
}

dependencies {
    implementation("androidx.health:health-services-client:1.1.0")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.activity:activity-compose:1.10.1")
    implementation("androidx.core:core-splashscreen:1.0.1")

    // A transitive dependency drags in kotlin-stdlib 1.9.21 (AIKIDO-2026-550292).
    // Pin it to the Kotlin plugin's own version, past the patched 2.1.0.
    constraints {
        implementation("org.jetbrains.kotlin:kotlin-stdlib:2.4.21") {
            because("AIKIDO-2026-550292: kotlin-stdlib must be >= 2.1.0")
        }
    }
    implementation("androidx.wear.compose:compose-material:1.4.1")
    implementation("androidx.wear.compose:compose-foundation:1.4.1")
    implementation("androidx.compose.material:material-icons-core:1.7.8")
    implementation("androidx.wear:wear:1.3.0")
    implementation("androidx.wear:wear-ongoing:1.1.0")

    implementation("com.google.android.gms:play-services-wearable:19.0.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-play-services:1.8.1")
    implementation(project(":shared-proto"))

    testImplementation("junit:junit:4.13.2")
}

kotlin {
    compilerOptions {
        jvmTarget = JvmTarget.JVM_21
    }
}
