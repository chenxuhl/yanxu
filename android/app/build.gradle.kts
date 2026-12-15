import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 签名：正式 keystore。key.properties 在 android/ 下（不入库），storeFile 相对 android/ 解析。
// 本地缺失时回退 debug 签名并警告；CI 由 workflow 把 secrets 写成 key.properties + keystore 文件。
// **签名决定覆盖安装与数据迁移**——证书变了用户必须卸载重装，丢全部历史数据。
import java.util.Properties
import java.io.FileInputStream

val keystoreProps = Properties().apply {
    val f = file("key.properties")
    if (f.exists()) FileInputStream(f).use { load(it) }
}
val hasReleaseSigning = keystoreProps["storeFile"] != null

android {
    namespace = "com.yanxu.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.yanxu.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = keystoreProps["keyAlias"] as String
                keyPassword = keystoreProps["keyPassword"] as String
                storeFile = file(keystoreProps["storeFile"] as String)  // 相对 android/ 解析
                storePassword = keystoreProps["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                // ponytail: 无正式 keystore 时回退 debug 签名仅自用调试；正式发版必须配 key.properties
                println("[WARN] key.properties 缺失，release 用 debug 签名——不能覆盖安装旧包！")
                signingConfig = signingConfigs.getByName("debug")
            }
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
