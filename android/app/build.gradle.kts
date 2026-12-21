plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
}

android {
    namespace = "com.musclesense.app"
    compileSdk = 36

    defaultConfig {
        applicationId = "com.musclesense"
        minSdk = 26
        targetSdk = 36
        versionCode = 13
        versionName = "0.0.12"
    }

    buildTypes {
        debug {
            // Keep pre-release installs and their private training data intact.
            applicationIdSuffix = ".app"
        }
        release {
            applicationIdSuffix = ".android"
            isDebuggable = false
        }
    }

    sourceSets["main"].assets.srcDir(rootProject.file("../content"))
    androidResources.noCompress += listOf("bin", "msa")

    buildFeatures {
        compose = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.activity.compose)
    implementation(libs.androidx.compose.foundation)
    implementation(libs.androidx.compose.material3)
    implementation(libs.androidx.compose.ui)
    implementation(libs.androidx.lifecycle.runtime)
    implementation(libs.kotlinx.coroutines.android)
    implementation("androidx.health.connect:connect-client:1.1.0")
    implementation("androidx.camera:camera-camera2:1.5.3")
    implementation("androidx.camera:camera-lifecycle:1.5.3")
    implementation("androidx.camera:camera-view:1.5.3")
    implementation("androidx.camera:camera-video:1.5.3")
    implementation("com.google.mlkit:genai-prompt:1.0.0")
    implementation("com.google.mlkit:pose-detection:18.0.0-beta5")
    testImplementation(libs.junit)
}
