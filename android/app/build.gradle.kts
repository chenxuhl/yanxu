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
val keyAlias = providers.gradleProperty("yanxuKeyAlias").orElse("")
val keyPass = providers.gradleProperty("yanxuKeyPassword").orElse("")
// Provider<String>.isNotEmpty 在 Gradle 9 的 Kotlin DSL 不可用（unresolved），改取 .get() 判长度
val hasReleaseSigning = ksFile.get().isNotEmpty() && ksPass.get().isNotEmpty() && keyAlias.get().isNotEmpty() && keyPass.get().isNotEmpty()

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
                keyAlias = keyAlias.get()
                keyPassword = keyPass.get()
                storeFile = file(ksFile.get())  // 相对 android/ 解析
                storePassword = ksPass.get()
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
