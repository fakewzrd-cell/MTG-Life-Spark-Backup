plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "app.lifespark.mtg.wear"
    compileSdk = 36

    defaultConfig {
        applicationId = "app.lifespark.mtg"
        minSdk = 30
        targetSdk = 36
        versionCode = 1
        versionName = "0.1"
    }

    buildTypes {
        debug {
            // Wear Data Layer requires the same app ID and signing key on both devices.
            applicationIdSuffix = ".oneviewqa"
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    implementation("androidx.fragment:fragment:1.9.2")
    implementation("androidx.wear:wear:1.4.0")
    implementation("com.google.android.gms:play-services-wearable:20.0.1")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
}
