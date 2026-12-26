import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

val keyProps = Properties()
val keys = rootProject.file("key.properties")
if (keys.exists()) keys.inputStream().use { keyProps.load(it) }
val isLab = providers.environmentVariable("SNAPJOLT_LAB").orNull == "1"
val releaseRequested = gradle.startParameter.taskNames.any { it.contains("release", true) }
if (!isLab && releaseRequested && !keys.exists()) {
    throw GradleException("Set up android/key.properties with an upload key. See docs/RELEASE.md.")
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
