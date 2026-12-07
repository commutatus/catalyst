import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

fun quoted(value: String) = "\"${value.replace("\"", "\\\"")}\""

android {
    namespace = "com.commutatus.catalyst"
    compileSdk = 36

    defaultConfig {
        applicationId = providers.gradleProperty("catalystApplicationId").get()
        minSdk = 28
        targetSdk = 36
        versionCode = providers.gradleProperty("catalystVersionCode").get().toInt()
        versionName = providers.gradleProperty("catalystVersionName").get()

        resValue("string", "app_name", providers.gradleProperty("catalystAppName").get())
        buildConfigField("String", "CATALYST_BASE_URL", quoted(providers.gradleProperty("catalystBaseUrl").get()))
        buildConfigField("String", "CATALYST_MOUNT_PATH", quoted(providers.gradleProperty("catalystMountPath").get()))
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
