import java.util.Properties
import java.util.Base64

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val keyProps = Properties()
val keys = rootProject.file("key.properties")
if (keys.exists()) keys.inputStream().use { keyProps.load(it) }
// Derive both app identity and signing from the same configuration as Dart.
val dartValues = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").filter { it.isNotEmpty() }
    .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
    .associate { it.substringBefore("=") to it.substringAfter("=", "") }
val isLab = dartValues["SNAPJOLT_LAB"] == "true"
val releaseRequested = gradle.startParameter.taskNames.any { it.contains("release", true) }
if (!isLab && releaseRequested) {
    val needed = listOf("FIREBASE_API_KEY", "FIREBASE_APP_ID", "FIREBASE_PROJECT_ID", "FIREBASE_SENDER_ID")
    if (!keys.exists() || needed.any { dartValues[it].isNullOrBlank() } ||
        !dartValues["API_ORIGIN"].orEmpty().startsWith("https://") ||
        dartValues["FIREBASE_PROJECT_ID"].orEmpty().startsWith("demo-")) {
        throw GradleException("Store builds need the upload key, Firebase and HTTPS. See docs/RELEASE.md or build with --dart-define=SNAPJOLT_LAB=true for local testing.")
    }
}

android {
    namespace = "dev.chakib.snapjolt"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.chakib.snapjolt"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "SnapJolt"
        manifestPlaceholders["allowLocalTraffic"] = "false"
    }

    signingConfigs {
        if (keys.exists()) {
            create("upload") {
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
                storeFile = rootProject.file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
            }
        }
    }
    buildTypes {
        debug {
            applicationIdSuffix = ".lab"
            manifestPlaceholders["appLabel"] = "SnapJolt Lab"
            manifestPlaceholders["allowLocalTraffic"] = "true"
        }
        maybeCreate("profile").apply {
            applicationIdSuffix = ".lab"
            manifestPlaceholders["appLabel"] = "SnapJolt Lab"
            manifestPlaceholders["allowLocalTraffic"] = "true"
            signingConfig = signingConfigs.getByName("debug")
        }
        release {
            if (isLab) {
                applicationIdSuffix = ".lab"
                manifestPlaceholders["appLabel"] = "SnapJolt Lab"
                manifestPlaceholders["allowLocalTraffic"] = "true"
                signingConfig = signingConfigs.getByName("debug")
            } else if (keys.exists()) {
                signingConfig = signingConfigs.getByName("upload")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}
flutter { source = "../.." }

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
