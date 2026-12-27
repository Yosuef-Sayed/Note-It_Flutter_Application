import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing is read from android/key.properties, which is git-ignored.
// See docs/RELEASE.md for how to create the upload keystore.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKeystore = keystorePropertiesFile.exists()
if (hasReleaseKeystore) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.codejoint.noteit"
    compileSdk = 37
    ndkVersion = "30.0.15729638"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Required by flutter_local_notifications (java.time on older APIs).
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.codejoint.noteit"
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeystore) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                // The key may lie in android/app, in android or next to pubspec.yaml.
                val name = File(keystoreProperties["storeFile"] as String).name
                storeFile = listOf(
                    file(keystoreProperties["storeFile"] as String),
                    rootProject.file(name),
                    rootProject.file("../$name"),
                ).first { it.exists() }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        // Benchmarks install next to the real app and never touch its data.
        getByName("profile") {
            applicationIdSuffix = ".profile"
        }
        release {
            // Without key.properties the release build is signed with the
            // debug key so it can be installed locally; such an APK must
            // never be uploaded to a store. The same goes for
            // `--android-project-arg=localInstall=true`, which updates a phone
            // that has an earlier local build without losing its notes.
            signingConfig = if (hasReleaseKeystore && !project.hasProperty("localInstall")) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    packaging {
        jniLibs {
            // Native AI libraries are loaded from the APK; keep them uncompressed
            // and page-aligned (required for 16 KB page-size devices).
            useLegacyPackaging = false
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // MainActivity watches the alarm plugin's "is ringing" state.
    implementation("androidx.lifecycle:lifecycle-livedata-core:2.9.4")
}

flutter {
    source = "../.."
}
