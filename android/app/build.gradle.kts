plugins {
    alias(libs.plugins.android)
    alias(libs.plugins.compose)
    alias(libs.plugins.kotlin.serialization)
}

// 앱이 붙을 서버. 비워 두면 개발 빌드는 가짜 상대가 있는 미리보기로 켜진다. 셋 다 앱에 담겨 나가는 공개용 값이다
fun given(name: String): String = "\"${providers.gradleProperty(name).orNull.orEmpty()}\""

android {
    namespace = "com.b1ueseoyoung.forus"
    compileSdk { version = release(37) { minorApiLevel = 1 } }
    defaultConfig {
        applicationId = "com.b1ueseoyoung.forus"
        minSdk = 29
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        buildConfigField("String", "HOST", given("forus.host"))
        buildConfigField("String", "KEY", given("forus.key"))
        buildConfigField("String", "SHOP", given("forus.shop"))
    }
    buildTypes { release { isMinifyEnabled = true; isShrinkResources = true; proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt")) } }
    buildFeatures { compose = true; buildConfig = true }
    compileOptions { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
    // 개인정보 처리방침은 아이폰 앱과 같은 파일을 담는다
    sourceSets { getByName("main") { assets.directories.add("../../legal") } }
    lint { checkReleaseBuilds = false }
}
kotlin { compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17) } }

dependencies {
    implementation(project(":core"))
    implementation(platform(libs.compose.bom)); implementation(libs.compose.foundation); implementation(libs.compose.material3)
    implementation(libs.activity.compose); implementation(libs.core); implementation(libs.lifecycle); implementation(libs.work)
    androidTestImplementation(libs.kotlin.test); androidTestImplementation(libs.test.runner); androidTestImplementation(libs.uiautomator)
}
