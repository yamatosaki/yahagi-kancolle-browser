import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseSigningPropertiesFile = file(
    System.getenv("YAHAGI_SIGNING_PROPERTIES")
        ?: "${System.getProperty("user.home")}/.yahagi-release/release-signing.properties",
)
val releaseSigningProperties = Properties()
val releaseSigningAvailable = releaseSigningPropertiesFile.isFile
if (releaseSigningAvailable) {
    FileInputStream(releaseSigningPropertiesFile).use(
        releaseSigningProperties::load,
    )
}
val releaseTaskRequested = gradle.startParameter.taskNames.any {
    it.contains("release", ignoreCase = true)
}
val separateMoraleDebug = providers.gradleProperty("yahagiMoraleDebug").orNull == "true"
if (releaseTaskRequested && !releaseSigningAvailable) {
    throw GradleException(
        "Release signing properties not found at $releaseSigningPropertiesFile",
    )
}

dependencies {
    // Cache integrity checks and atomic file replacement also run on API 24/25.
    // The NIO variant backports java.nio.file without weakening those checks.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs_nio:2.1.5")
    implementation("androidx.webkit:webkit:1.16.0")
    implementation("com.google.code.gson:gson:2.11.0")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20250517")
    androidTestImplementation("androidx.test:core:1.7.0")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
    androidTestImplementation("androidx.test:runner:1.7.0")
}

android {
    namespace = "app.yahagi.kancollebrowser"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    lint {
        lintConfig = rootProject.file("lint.xml")
    }

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.yahagi.kancollebrowser"
        manifestPlaceholders["yahagiAppLabel"] = "ヤハギ"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    signingConfigs {
        if (releaseSigningAvailable) {
            create("release") {
                keyAlias = releaseSigningProperties.getProperty("keyAlias")
                keyPassword = releaseSigningProperties.getProperty("keyPassword")
                storeFile = file(releaseSigningProperties.getProperty("storeFile"))
                storePassword = releaseSigningProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        debug {
            if (separateMoraleDebug) {
                applicationIdSuffix = ".morale_debug"
                manifestPlaceholders["yahagiAppLabel"] = "ヤハギ Debug"
            }
        }
        release {
            if (releaseSigningAvailable) {
                signingConfig = signingConfigs.getByName("release")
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
