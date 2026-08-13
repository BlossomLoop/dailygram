plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.dailygram.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.dailygram.app"
        minSdk = 28
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        testInstrumentationRunner = "com.dailygram.app.DailyGramHostTestRunner"
    }

    sourceSets {
        getByName("androidTest").assets.srcDir("../../test/fixtures/database")
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

val androidTestFrameworkJars = providers.provider {
    val optionalDirectory = File(
        android.sdkDirectory,
        "platforms/android-${android.compileSdk}/optional",
    )
    listOf(
        File(optionalDirectory, "android.test.base.jar"),
        File(optionalDirectory, "android.test.runner.jar"),
    )
}

dependencies {
    androidTestCompileOnly(files(androidTestFrameworkJars))
    androidTestImplementation("androidx.sqlite:sqlite-bundled:2.7.0")
    androidTestImplementation("androidx.work:work-runtime:2.11.2")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
