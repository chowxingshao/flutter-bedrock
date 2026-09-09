plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Push (Firebase Cloud Messaging) is opt-in — this template ships no
    // `google-services.json`. To enable push:
    //  1. Add your own `google-services.json` under android/app/.
    //  2. Add the `com.google.gms:google-services` classpath in the root
    //     build.gradle(.kts) and apply `id("com.google.gms.google-services")`
    //     here (after the Android/Flutter plugins).
}

android {
    namespace = "com.example.app_template"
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
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.app_template"
        // FlutterFire (firebase_core) requires a minimum SDK of 23; 24 is a
        // slightly safer floor for plugins in general, so it's the effective
        // minimum here regardless of Flutter's own default.
        minSdk = maxOf(24, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build (see
            // docs/13-deployment.md). Signing with the debug keys for now, so
            // `flutter run --release` works with no committed keystore.
            signingConfig = signingConfigs.getByName("debug")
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
