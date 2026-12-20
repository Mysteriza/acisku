import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release credentials never enter the repo. `key.properties` is gitignored.
val keystoreProperties = Properties()
val keystoreFile = rootProject.file("key.properties")
if (keystoreFile.exists()) {
    keystoreProperties.load(FileInputStream(keystoreFile))
}

android {
    namespace = "com.acisku.acisku"
    // 37: flutter_local_notifications 23 membutuhkan compileSdk 37.
    compileSdk = 37
    // Pinned to the actually installed NDK. `flutter.ndkVersion` may
    // point to another version, and Gradle then stops with "NDK is not
    // installed" when the sqlite3/sqlcipher hook needs to compile.
    ndkVersion = "28.2.13676358"

    compileOptions {
        // Required by flutter_local_notifications for java.time date/time APIs
        // below Android 12.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.acisku.acisku"
        // 26 minimum: Android Keystore and the lifecycle behavior required by
        // the Acisku security layer are unstable below API 26.
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystoreFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = (keystoreProperties["storeFile"] as String?)?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Without key.properties, the release build uses the debug key so CI
            // does not fail, but its SHA-1 differs from the real release key.
            signingConfig = if (keystoreFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // R8 removes unused Java/Kotlin code and shrinks
            // resources. Flutter plugins contribute their own keep rules.
            isMinifyEnabled = true
            isShrinkResources = true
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
