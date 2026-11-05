# ProGuard / R8 keep rules for flutter_bedrock.
#
# R8 is DISABLED by default (`isMinifyEnabled = false` in build.gradle.kts).
# These rules exist so that flipping that one line to `true` works without a
# round of runtime ClassNotFoundException debugging. Every rule below covers a
# dependency that this template actually ships.
#
# When you add a library that reflects over classes (most JSON/serialization
# and DI libraries do), add its keep rules here.

# ---------------------------------------------------------------------------
# Flutter embedding
# ---------------------------------------------------------------------------
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# ---------------------------------------------------------------------------
# Drift / SQLite (sqlite3_flutter_libs loads the native library by name)
# ---------------------------------------------------------------------------
-keep class com.tekartik.sqflite.** { *; }
-keep class org.sqlite.** { *; }
-dontwarn org.sqlite.**

# ---------------------------------------------------------------------------
# Firebase Cloud Messaging (push is opt-in — harmless when unused)
# ---------------------------------------------------------------------------
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# ---------------------------------------------------------------------------
# flutter_local_notifications — serializes scheduled notifications with Gson,
# which resolves generics reflectively through TypeToken.
# ---------------------------------------------------------------------------
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keep class * extends com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod
-keepattributes InnerClasses
# Gson's TypeToken must keep its generic signature to resolve types at runtime.
-keep,allowobfuscation,allowshrinking class com.google.gson.reflect.TypeToken
-keep,allowobfuscation,allowshrinking class * extends com.google.gson.reflect.TypeToken

# ---------------------------------------------------------------------------
# local_auth — BiometricPrompt callbacks are invoked reflectively.
# ---------------------------------------------------------------------------
-keep class androidx.biometric.** { *; }
-dontwarn androidx.biometric.**

# ---------------------------------------------------------------------------
# Play Core — referenced by Flutter's deferred-components support even when
# deferred components are unused. Without this, R8 fails on missing classes.
# ---------------------------------------------------------------------------
-dontwarn com.google.android.play.core.**

# ---------------------------------------------------------------------------
# Keep annotations and line numbers so release crash reports stay readable.
# ---------------------------------------------------------------------------
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# ---------------------------------------------------------------------------
# Kotlin coroutines / metadata
# ---------------------------------------------------------------------------
-keepclassmembers class kotlinx.coroutines.** { volatile <fields>; }
-dontwarn kotlinx.coroutines.**
-keep class kotlin.Metadata { *; }
