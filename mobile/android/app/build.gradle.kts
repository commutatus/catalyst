import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

fun quoted(value: String) = "\"${value.replace("\"", "\\\"")}\""

android {
    namespace = "com.commutatus.cmadmin"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.commutatus.cmadmin"
        minSdk = 28
        targetSdk = 35
        versionCode = 1
        versionName = "1.0.0"

        buildConfigField("String", "CM_ADMIN_BASE_URL", quoted(providers.gradleProperty("cmAdminBaseUrl").get()))
        buildConfigField("String", "CM_ADMIN_MOUNT_PATH", quoted(providers.gradleProperty("cmAdminMountPath").get()))
    }

    buildFeatures {
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

dependencies {
    implementation("dev.hotwire:core:1.4.1")
    implementation("dev.hotwire:navigation-fragments:1.4.1")
    implementation("com.google.android.material:material:1.12.0")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.9.4")
}
