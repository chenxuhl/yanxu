plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 签名：正式 keystore。凭据不写在脚本里（import java.util 在 project script 与 AGP 类路径冲突报 ambiguous），
// 而由外部注入 Gradle 属性：本地 android/key.properties + install-hooks 同级的 tools/prepare-signing.sh，
// CI 由 workflow 写入 -P 参数（gradle -PstoreFile=... 等）。四项全在 → 正式签名；缺任何一项 → 回退 debug 并警告。
// **签名决定覆盖安装与数据迁移**——证书变了用户必须卸载重装，丢全部历史数据。
val ksFile = providers.gradleProperty("yanxuStoreFile").orElse("")
val ksPass = providers.gradleProperty("yanxuStorePassword").orElse("")
val ksAlias = providers.gradleProperty("yanxuKeyAlias").orElse("")   // 勿名 keyAlias——与 signingConfig 扩展属性冲突（解析成 Char）
val ksKeyPass = providers.gradleProperty("yanxuKeyPassword").orElse("")
val hasReleaseSigning = ksFile.get().isNotEmpty() && ksPass.get().isNotEmpty() && ksAlias.get().isNotEmpty() && ksKeyPass.get().isNotEmpty()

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
                keyAlias = ksAlias.get()
                keyPassword = ksKeyPass.get()
                storeFile = file(ksFile.get())  // 相对 android/ 解析
                storePassword = ksPass.get()
            }
        }
        // 统一签名（2026-12-15 签名事故后定案）：仓库内置 keystore = 全部历史 release 包
        // 的签名钥匙（androiddebugkey/android 是 debug 标准公开凭据，非机密）。
        // debug 与 release 都用它——任何机器任何路径打出的包同签名，覆盖安装链不因
        // 开发者换机而断（换 keystore = 用户强制卸载 = 历史数据全丢）。
        create("unified") {
            keyAlias = "androiddebugkey"
            keyPassword = "android"
            storeFile = rootProject.file("yanxu.keystore")
            storePassword = "android"
        }
    }

    buildTypes {
        debug {
            signingConfig = signingConfigs.getByName("unified")
        }
        release {
            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            } else {
                signingConfig = signingConfigs.getByName("unified")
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
