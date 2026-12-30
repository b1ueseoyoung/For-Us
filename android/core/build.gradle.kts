// 화면이 없는 규칙과 서버 연결. 아이폰의 ForUSCore 와 같은 일을 한다
plugins {
    alias(libs.plugins.kotlin.jvm)
    alias(libs.plugins.kotlin.serialization)
}
java { sourceCompatibility = JavaVersion.VERSION_17; targetCompatibility = JavaVersion.VERSION_17 }
kotlin { compilerOptions { jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17); allWarningsAsErrors.set(false) } }
dependencies {
    api(libs.coroutines); api(libs.serialization); implementation(libs.okhttp)
    testImplementation(libs.kotlin.test); testImplementation(libs.coroutines.test)
}
tasks.test { testLogging { events("passed", "failed", "skipped"); exceptionFormat = org.gradle.api.tasks.testing.logging.TestExceptionFormat.FULL } }
