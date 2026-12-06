import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeyPropertiesFile = rootProject.file("key.properties")
val releaseKeyProperties = Properties()
if (releaseKeyPropertiesFile.exists()) {
    FileInputStream(releaseKeyPropertiesFile).use { releaseKeyProperties.load(it) }
}

android {
    namespace = "com.anshumank.focusora"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.anshumank.focusora"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true
    }

    signingConfigs {
        create("release") {
            if (releaseKeyPropertiesFile.exists()) {
                val keyStorePath = releaseKeyProperties.getProperty("storeFile")
                if (!keyStorePath.isNullOrBlank()) {
                    storeFile = rootProject.file(keyStorePath)
                }
                storeType = releaseKeyProperties.getProperty("storeType") ?: "JKS"
                storePassword = releaseKeyProperties.getProperty("storePassword") ?: ""
                keyAlias = releaseKeyProperties.getProperty("keyAlias") ?: ""
                keyPassword = releaseKeyProperties.getProperty("keyPassword") ?: ""
            }
        }
    }

    buildTypes {
        release {
            // Keep notification receiver code and resources working in the shrunk APK.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            // Production and sideload release variants must never use the Android debug key.
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

gradle.taskGraph.whenReady {
    val releasePackagingRequested = allTasks.any { task ->
        task.name.contains("Release") &&
            (task.name.startsWith("assemble") ||
                task.name.startsWith("bundle") ||
                task.name.startsWith("package"))
    }

    if (releasePackagingRequested) {
        if (!releaseKeyPropertiesFile.isFile) {
            throw GradleException(
                "Release signing is required: android/key.properties is missing. " +
                    "Copy android/key.properties.example to android/key.properties and " +
                    "set storeFile, storePassword, keyAlias, and keyPassword."
            )
        }

        val requiredProperties = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
        val missingProperties = requiredProperties.filter {
            releaseKeyProperties.getProperty(it).isNullOrBlank()
        }
        if (missingProperties.isNotEmpty()) {
            throw GradleException(
                "Release signing configuration is incomplete in android/key.properties. " +
                    "Missing: ${missingProperties.joinToString()}."
            )
        }

        val keyStorePath = releaseKeyProperties.getProperty("storeFile")
        val keyStoreFile = rootProject.file(keyStorePath)
        if (!keyStoreFile.isFile) {
            throw GradleException(
                "Release keystore was not found at ${keyStoreFile.absolutePath}. " +
                    "Check the storeFile entry in android/key.properties."
            )
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    testImplementation("junit:junit:4.13.2")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
