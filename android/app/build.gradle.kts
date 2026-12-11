import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val allowDebugReleaseSigning =
    project.findProperty("allowDebugReleaseSigning")?.toString()?.toBoolean() == true

val requiredSigningProps = listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
    val missingSigningProps = requiredSigningProps.filter {
        keystoreProperties.getProperty(it).isNullOrBlank()
    }
    if (missingSigningProps.isNotEmpty()) {
        throw GradleException(
            "Invalid android/key.properties: missing or blank properties: ${missingSigningProps.joinToString(", ")}"
        )
    }
}

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

android {
    namespace = "com.oralytics.oralytics_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Application ID & Target SDK
        applicationId = "com.oralytics.oralytics_app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    packaging {
        // Disabled keepDebugSymbols to avoid missing NDK strip tool requirement during bundleRelease
        // jniLibs {
        //     keepDebugSymbols.add("**/*.so")
        // }
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")?.trim()
                keyPassword = keystoreProperties.getProperty("keyPassword")?.trim()
                storeFile = keystoreProperties.getProperty("storeFile")?.trim()?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")?.trim()
            }
        }
    }

    buildTypes {
        release {
            val requestedReleaseTask = gradle.startParameter.taskNames.any {
                it.contains("bundleRelease", ignoreCase = true) ||
                    it.contains("assembleRelease", ignoreCase = true)
            }
            if (keystorePropertiesFile.exists()) {
                signingConfig = signingConfigs.getByName("release")
            } else if (allowDebugReleaseSigning) {
                println(
                    "[ORALYTICS SIGNING WARNING] Using debug signing for local/CI staging verification because allowDebugReleaseSigning=true."
                )
                signingConfig = signingConfigs.getByName("debug")
            } else if (requestedReleaseTask) {
                throw GradleException(
                    "Release signing configuration missing: create android/key.properties with storeFile, storePassword, keyAlias, and keyPassword (or pass -PallowDebugReleaseSigning=true for local staging/CI test builds)."
                )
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
