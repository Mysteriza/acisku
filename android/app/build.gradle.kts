import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Kredensial rilis tidak pernah masuk repo. `key.properties` di-gitignore.
val keystoreProperties = Properties()
val keystoreFile = rootProject.file("key.properties")
if (keystoreFile.exists()) {
    keystoreProperties.load(FileInputStream(keystoreFile))
}

android {
    namespace = "com.acisku.acisku"
    // 37: flutter_local_notifications 23 membutuhkan compileSdk 37.
    compileSdk = 37
    // Dipatok ke NDK yang benar-benar terpasang. `flutter.ndkVersion` bisa
    // menunjuk versi lain, dan Gradle lalu berhenti dengan "NDK is not
    // installed" saat hook sqlite3/sqlcipher perlu dikompilasi.
    ndkVersion = "28.2.13676358"

    compileOptions {
        // Dibutuhkan flutter_local_notifications untuk API tanggal/waktu
        // java.time di bawah Android 12.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.acisku.acisku"
        // 26 minimum: Android Keystore dan perilaku lifecycle yang dibutuhkan
        // lapisan keamanan Acisku tidak stabil di bawah API 26.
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
            // Tanpa key.properties, build rilis memakai kunci debug supaya CI
            // tidak gagal, tetapi SHA-1-nya berbeda dari kunci rilis asli.
            signingConfig = if (keystoreFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // R8 membuang kode Java/Kotlin yang tidak terpakai dan merapatkan
            // resource. Plugin Flutter menyumbang keep-rule sendiri.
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
