import java.io.FileInputStream
import java.util.Properties

// Release signing is read from `android/key.properties` (git-ignored — see
// `key.properties.example` for the shape). The file is optional: when it is
// absent the release build falls back to the debug keystore so a fresh clone
// still builds with zero setup. See docs/ci-cd.md and docs/deployment.md.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Push (Firebase Cloud Messaging) is opt-in — this template ships no
    // `google-services.json`. To enable push:
    //  1. Add each flavor's `google-services.json` under
    //     android/app/src/<dev|staging|prod>/ (one Firebase app per id).
    //  2. Add the `com.google.gms:google-services` classpath in the root
    //     build.gradle(.kts) and apply `id("com.google.gms.google-services")`
    //     here (after the Android/Flutter plugins).
}

android {
    namespace = "com.example.flutterbedrock"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required by flutter_local_notifications (uses java.time APIs).
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // Change this to your own unique Application ID before your first
        // release — it is permanent once published. See docs/deployment.md.
        applicationId = "com.example.flutterbedrock"
        // FlutterFire (firebase_core) requires a minimum SDK of 23; 24 is a
        // slightly safer floor for plugins in general, so it's the effective
        // minimum here regardless of Flutter's own default.
        minSdk = maxOf(24, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Native flavors (docs/deployment.md#flavors). Run with
    // `flutter run --flavor <dev|staging|prod>`; a plain `flutter run` is dev
    // (pubspec `default-flavor`). tool/native_contract.json pins every value
    // below and tool/check_native_config.dart enforces it. Keep
    // applicationIdSuffix before resValue in each block: the check relies on
    // the order. prod has no suffix: its id is the one you publish.
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Bedrock Dev")
            manifestPlaceholders["deepLinkScheme"] = "bedrockdev"
            manifestPlaceholders["linkHost"] = "dev.links.example.com"
        }
        create("staging") {
            dimension = "env"
            applicationIdSuffix = ".stg"
            resValue("string", "app_name", "Bedrock Stg")
            manifestPlaceholders["deepLinkScheme"] = "bedrockstg"
            manifestPlaceholders["linkHost"] = "stg.links.example.com"
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "Flutter Bedrock")
            manifestPlaceholders["deepLinkScheme"] = "bedrock"
            manifestPlaceholders["linkHost"] = "links.example.com"
        }
    }

    signingConfigs {
        // Only declared when key.properties exists — an AGP signing config with
        // null fields fails the build rather than falling back.
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                if (keystorePropertiesFile.exists()) {
                    signingConfigs.getByName("release")
                } else {
                    // Loud on purpose: a silently debug-signed AAB that Play
                    // rejects hours later is the failure mode this replaces.
                    logger.lifecycle(
                        "WARNING: android/key.properties not found — signing the " +
                            "RELEASE build with the DEBUG keystore. The artifact is " +
                            "NOT publishable. See docs/ci-cd.md#android-signing.",
                    )
                    signingConfigs.getByName("debug")
                }

            // R8 is off by default: this template ships no backend, so there is
            // no app code to shrink meaningfully, and minification obscures
            // stack traces for people evaluating the template. To enable it,
            // flip this one line to `true` (keep `proguard-rules.pro`, which
            // already carries the keep rules the bundled plugins need).
            isMinifyEnabled = false
            isShrinkResources = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Backports java.time for flutter_local_notifications on older Android.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
