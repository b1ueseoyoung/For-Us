plugins {
    alias(libs.plugins.android)
    alias(libs.plugins.compose)
    alias(libs.plugins.kotlin.serialization)
}

// 앱이 붙을 서버. 비워 두면 개발 빌드는 가짜 상대가 있는 미리보기로 켜진다. 셋 다 앱에 담겨 나가는 공개용 값이다
fun given(name: String): String = "\"${providers.gradleProperty(name).orNull.orEmpty()}\""

// 알림을 받는 데 쓰는 Firebase 의 공개용 값. 콘솔에서 받은 google-services.json 을 이 폴더에 두면 읽는다. 없으면 알림만 오지 않는다
fun firebase(): String {
    val file = file("google-services.json").takeIf { it.exists() } ?: return "\"\""
    fun Any?.at(k: String): Any? = (this as? Map<*, *>)?.get(k)
    val all = groovy.json.JsonSlurper().parse(file)
    val app = (all.at("client") as List<*>).first { it.at("client_info").at("android_client_info").at("package_name") == "com.b1ueseoyoung.forus" }
    return "\"${all.at("project_info").at("project_id")}|${app.at("client_info").at("mobilesdk_app_id")}|${(app.at("api_key") as List<*>).first().at("current_key")}\""
}

// Play 에 올릴 파일을 서명하는 열쇠. 없으면 서명하지 않은 배포용 파일이 나온다
val upload: String? = providers.environmentVariable("ANDROID_KEY_FILE").orNull

android {
    namespace = "com.b1ueseoyoung.forus"
    compileSdk { version = release(37) { minorApiLevel = 1 } }
    defaultConfig {
        applicationId = "com.b1ueseoyoung.forus"
        minSdk = 29
        targetSdk = 36
        versionCode = providers.gradleProperty("forus.build").orNull?.toInt() ?: 1
        versionName = providers.gradleProperty("forus.version").orNull ?: "1.0"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        buildConfigField("String", "HOST", given("forus.host"))
        buildConfigField("String", "KEY", given("forus.key"))
        buildConfigField("String", "SHOP", given("forus.shop"))
        buildConfigField("String", "FIREBASE", firebase())
    }
    if (upload != null) signingConfigs { create("play") {
        storeFile = file(upload); keyAlias = "upload"
        providers.environmentVariable("ANDROID_KEY_PASSWORD").orNull.let { storePassword = it; keyPassword = it }
    } }
    buildTypes { release {
        isMinifyEnabled = true; isShrinkResources = true; proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
        if (upload != null) signingConfig = signingConfigs.getByName("play")
    } }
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
    implementation(libs.firebase); implementation(libs.revenuecat)
    androidTestImplementation(libs.kotlin.test); androidTestImplementation(libs.test.runner); androidTestImplementation(libs.uiautomator)
}
