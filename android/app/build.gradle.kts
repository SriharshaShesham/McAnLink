plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
}

// Build number = 1000 + commits on this branch, so every build (stable or
// nightly) counts up; the updaters compare it. MCANLINK_CHANNEL=nightly
// marks a nightly build in the version name.
val mcanlinkVersion = "1.0.1"
val buildNumber = 1000 + providers.exec {
    commandLine("git", "rev-list", "--count", "HEAD")
    isIgnoreExitValue = true
}.standardOutput.asText.map { it.trim().toIntOrNull() ?: 0 }.getOrElse(0)
val nightly = providers.environmentVariable("MCANLINK_CHANNEL").getOrElse("stable") == "nightly"

android {
    namespace = "dev.mcanlink.app"
    compileSdk = 35

    defaultConfig {
        applicationId = "dev.mcanlink.app"
        minSdk = 29
        targetSdk = 35
        versionCode = buildNumber
        versionName = if (nightly) "$mcanlinkVersion-nightly.$buildNumber" else mcanlinkVersion
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    // Two distributions, as the research recommends: Play (no SMS/call-log
    // permissions, no ADB features) and Direct (everything, developer-verified).
    flavorDimensions += "distribution"
    productFlavors {
        create("play") {
            dimension = "distribution"
            // Play builds update through Google Play.
            buildConfigField("String", "UPDATE_REPO", "\"\"")
        }
        create("direct") {
            dimension = "distribution"
            applicationIdSuffix = ".direct"
            // Public repo that holds only release files (the code repo is private).
            buildConfigField("String", "UPDATE_REPO", "\"SriharshaShesham/McAnLink\"")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
    buildFeatures {
        compose = true
        buildConfig = true
    }
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.lifecycle.service)
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.compose.ui)
    implementation(libs.androidx.compose.ui.tooling.preview)
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.material.icons.core)
    implementation(libs.androidx.lifecycle.runtime.compose)
    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.androidx.biometric)
    implementation(libs.mlkit.document.scanner)

    testImplementation(libs.junit)
}
