import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing lives in android/key.properties, which is gitignored.
//
// The keystore (android/app/icc-release.jks) and its passwords must be backed up:
// if either is lost, Android will refuse to update the app in place and every
// phone would have to uninstall -- losing its unsynced scans.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKey = keystorePropertiesFile.exists()
if (hasReleaseKey) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.evouchers.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The offline edition is a separate app so both can live on one phone:
        //   flutter build apk --release --dart-define=OFFLINE=true
        val offlineBuild = ((project.findProperty("dart-defines") as String?) ?: "")
            .split(",")
            .filter { it.isNotBlank() }
            .any { encoded ->
                runCatching {
                    String(Base64.getDecoder().decode(encoded.trim())) == "OFFLINE=true"
                }.getOrDefault(false)
            }

        applicationId = if (offlineBuild) "com.evouchers.app.offline" else "com.evouchers.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Falls back to the debug key only when key.properties is absent (for
            // example on a fresh clone), so a build never fails silently signing
            // with the wrong key on a machine that should have it.
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "WARNING: android/key.properties not found. The release APK is " +
                        "signed with the DEBUG key and cannot be updated in place later."
                )
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
