plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.omnipos.omni_delivery_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "30.0.16248370"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.omnipos.omni_delivery_mobile"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

afterEvaluate {
    val verName = android.defaultConfig.versionName ?: "1.0.0"
    val flutterApkDir = rootProject.layout.buildDirectory.dir("app/outputs/flutter-apk").get().asFile

    tasks.findByName("assembleRelease")?.doLast {
        val src = File(flutterApkDir, "app-release.apk")
        val altSrc = layout.buildDirectory.file("outputs/apk/release/app-release.apk").get().asFile
        val apkSource = if (src.exists()) src else altSrc
        if (apkSource.exists()) {
            flutterApkDir.mkdirs()
            apkSource.copyTo(File(flutterApkDir, "Multi-Shop-v$verName.apk"), overwrite = true)
        }
    }

    tasks.findByName("assembleDebug")?.doLast {
        val src = File(flutterApkDir, "app-debug.apk")
        val altSrc = layout.buildDirectory.file("outputs/apk/debug/app-debug.apk").get().asFile
        val apkSource = if (src.exists()) src else altSrc
        if (apkSource.exists()) {
            flutterApkDir.mkdirs()
            apkSource.copyTo(File(flutterApkDir, "Multi-Shop-v$verName-debug.apk"), overwrite = true)
        }
    }
}
