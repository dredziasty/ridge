import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties().apply {
    val propsFile = rootProject.file("key.properties")
    if (propsFile.exists()) {
        FileInputStream(propsFile).use { load(it) }
    }
}

fun resolveSigningSetting(propKey: String, envKey: String): String? {
    val fromEnv = System.getenv(envKey)?.trim()
    if (!fromEnv.isNullOrEmpty()) return fromEnv
    val fromProps = keystoreProperties.getProperty(propKey)?.trim()
    return fromProps?.takeIf { it.isNotEmpty() }
}

val releaseStoreFileRaw = resolveSigningSetting("storeFile", "RIDGE_KEYSTORE_PATH")
val releaseStorePassword = resolveSigningSetting("storePassword", "RIDGE_KEYSTORE_PASSWORD")
val releaseKeyAlias = resolveSigningSetting("keyAlias", "RIDGE_KEY_ALIAS")
val releaseKeyPassword = resolveSigningSetting("keyPassword", "RIDGE_KEY_PASSWORD")

val releaseStoreFile: File? = releaseStoreFileRaw?.let { raw ->
    val candidate = File(raw)
    if (candidate.isAbsolute) candidate else rootProject.file(raw)
}

val hasReleaseSigningConfig = releaseStoreFile != null &&
    releaseStoreFile.exists() &&
    releaseStorePassword != null &&
    releaseKeyAlias != null &&
    releaseKeyPassword != null

android {
    namespace = "org.ridge.mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "org.ridge.mobile"
        minSdk = maxOf(flutter.minSdkVersion, 24)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appName"] = "Ridge"
        manifestPlaceholders["oidcCallbackScheme"] = "ridge"
    }

    signingConfigs {
        if (hasReleaseSigningConfig) {
            create("release") {
                storeFile = releaseStoreFile
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
            versionNameSuffix = "-dev"
            manifestPlaceholders["appName"] = "Ridge Dev"
            manifestPlaceholders["oidcCallbackScheme"] = "ridge-dev"
        }
        release {
            if (hasReleaseSigningConfig) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
        matching { it.name == "profile" }.configureEach {
            applicationIdSuffix = ".profile"
            versionNameSuffix = "-profile"
            manifestPlaceholders["appName"] = "Ridge Profile"
            manifestPlaceholders["oidcCallbackScheme"] = "ridge-dev"
        }
    }
}

gradle.taskGraph.whenReady {
    val buildingRelease = allTasks.any { task ->
        val name = task.name.lowercase()
        name.contains("release") && (
            name.startsWith("assemble") ||
                name.startsWith("bundle") ||
                name.startsWith("package")
            )
    }
    if (buildingRelease && !hasReleaseSigningConfig) {
        val missingHint = if (releaseStoreFile != null && !releaseStoreFile.exists()) {
            "Keystore file not found at: ${releaseStoreFile.absolutePath}"
        } else {
            "Missing signing credentials."
        }
        throw GradleException(
            "Release Android signing is not configured ($missingHint). " +
                "Create apps/mobile/android/key.properties (see key.properties.example) " +
                "or set RIDGE_KEYSTORE_PATH, RIDGE_KEYSTORE_PASSWORD, RIDGE_KEY_ALIAS, " +
                "and RIDGE_KEY_PASSWORD. Never ship a debug-signed release APK."
        )
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    implementation("androidx.core:core-splashscreen:1.0.1")
}

flutter {
    source = "../.."
}
