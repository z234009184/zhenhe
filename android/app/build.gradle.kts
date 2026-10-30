import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val signingPropertiesFile = rootProject.file("key.properties")
val signingProperties = Properties()
if (signingPropertiesFile.isFile) {
    signingPropertiesFile.inputStream().use { signingProperties.load(it) }
}

gradle.taskGraph.whenReady {
    if (!signingPropertiesFile.isFile && allTasks.any { it.name.endsWith("Release", ignoreCase = true) }) {
        throw GradleException("缺少 android/key.properties，见 docs/android_signing.md")
    }
}

android {
    signingConfigs {
        create("release") {
            if (signingPropertiesFile.isFile) {
                storeFile = file(signingProperties.getProperty("storeFile"))
                storePassword = signingProperties.getProperty("storePassword")
                keyAlias = signingProperties.getProperty("keyAlias")
                keyPassword = signingProperties.getProperty("keyPassword")
            }
        }
    }
    namespace = "com.zhenhe.app"
    compileSdk = flutter.compileSdkVersion
    // ndkVersion = "27.0.12077973"
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlin {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.zhenhe.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        debug {
            applicationIdSuffix = ".debug"
        }
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

dependencies {
    // 1. 修复方法调用语法
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")

    // 2. 修复 fileTree 参数格式
//    implementation(fileTree(mapOf(
//        "include" to listOf("*.jar", "*.aar"),
//        "dir" to "../../plugins/sxwl_ads_plugin/android/libs"
//    )))

    // 3. 统一使用 AndroidX 库（移除 support 库）
    implementation("com.squareup.okhttp3:okhttp:3.8.0")
    implementation("com.squareup.okio:okio:1.13.0")
    implementation("com.google.code.gson:gson:2.8.0")
    implementation("androidx.appcompat:appcompat:1.2.0")
    implementation("androidx.cardview:cardview:1.0.0")
    implementation("androidx.legacy:legacy-support-v4:1.0.0")
    implementation("androidx.multidex:multidex:2.0.1") // 更新新版依赖
    implementation("androidx.recyclerview:recyclerview:1.2.0")
    implementation("androidx.annotation:annotation:1.3.0") // 替代 support-annotations
}

flutter {
    source = "../.."
}
