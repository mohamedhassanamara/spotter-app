import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

// One version for the phone and the watch: pubspec.yaml ("1.1.0+2").
val pubspecVersion = Regex("""^version:\s*([^+\s]+)\+(\d+)""", RegexOption.MULTILINE).find(rootProject.file("../pubspec.yaml").readText())!!.groupValues

android {
    namespace = "com.hassan.spotter.wear"
    compileSdk = 37

    defaultConfig {
        // The same id and signature as the phone app: only then do the two find each other.
        applicationId = "com.hassan.spotter"
        // Wear OS 3, the oldest that Google Play and Compose for Wear OS support.
        minSdk = 30
        targetSdk = 36
        versionName = pubspecVersion[1]
        // Google Play wants a number of its own for each app under one id.
        versionCode = 30_000_000 + pubspecVersion[2].toInt()
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildTypes {
        release {
            // As in app/: the debug keys, until there is a signing key for Google Play. Both apps must use the same one.
            signingConfig = signingConfigs.getByName("debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        }
        // The Flutter Gradle plugin asks every module for it.
        if (findByName("profile") == null) create("profile") { initWith(getByName("debug")) }
    }
}

kotlin {
    compilerOptions { jvmTarget = JvmTarget.JVM_17 }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2026.06.01"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.activity:activity-compose:1.13.1")
    implementation("androidx.wear.compose:compose-foundation:1.7.2")
    implementation("androidx.wear.compose:compose-material3:1.7.2")

    // Recording: sensors, the ongoing workout on the watch face, always-on.
    implementation("androidx.health:health-services-client:1.1.0")
    implementation("androidx.wear:wear-ongoing:1.1.1")
    implementation("androidx.wear:wear:1.4.0")
    implementation("androidx.core:core-ktx:1.17.0")
    implementation("androidx.concurrent:concurrent-futures-ktx:1.3.0")

    // The link with the phone.
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
    // It asks for a Fragment from before permission requests as the watch app makes them.
    constraints { implementation("androidx.fragment:fragment:1.8.9") }
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-play-services:1.10.2")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.9.0")

    // The tile and the watch-face complications.
    implementation("androidx.wear.tiles:tiles:1.6.2")
    implementation("androidx.wear.protolayout:protolayout-material3:1.4.2")
    implementation("androidx.wear.watchface:watchface-complications-data-source-ktx:1.3.0")

    testImplementation("junit:junit:4.13.2")
}
