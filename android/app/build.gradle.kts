import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    id("dev.flutter.flutter-gradle-plugin")
}

fun buildValue(
    primaryProperty: String,
    fallbackProperty: String,
    environmentKey: String,
): String? {
    return providers.gradleProperty(primaryProperty).orNull?.takeIf { it.isNotBlank() }
        ?: providers.gradleProperty(fallbackProperty).orNull?.takeIf { it.isNotBlank() }
        ?: providers.environmentVariable(environmentKey).orNull?.takeIf { it.isNotBlank() }
}

fun buildFlag(
    primaryProperty: String,
    fallbackProperty: String,
    environmentKey: String,
    defaultValue: Boolean = false,
): Boolean {
    return buildValue(primaryProperty, fallbackProperty, environmentKey)
        ?.equals("true", ignoreCase = true)
        ?: defaultValue
}

val enableOllvm = buildFlag("cfg.ollvm", "cfg.o", "OLLVM_ENABLED")
val ollvmCCompiler = buildValue(
    "cfg.ollvm.cCompiler",
    "cfg.o.c",
    "OLLVM_C_COMPILER",
)
val ollvmCxxCompiler = buildValue(
    "cfg.ollvm.cxxCompiler",
    "cfg.o.cc",
    "OLLVM_CXX_COMPILER",
)
val ollvmCompilerLauncher = buildValue(
    "cfg.ollvm.compilerLauncher",
    "cfg.o.cl",
    "OLLVM_COMPILER_LAUNCHER",
)
val ollvmFla = buildFlag("cfg.ollvm.fla", "cfg.o.f", "OLLVM_FLA")
val ollvmSub = buildFlag(
    "cfg.ollvm.sub",
    "cfg.o.s",
    "OLLVM_SUB",
    defaultValue = true,
)
val ollvmBcf = buildFlag("cfg.ollvm.bcf", "cfg.o.b", "OLLVM_BCF")
val ollvmSplit = buildFlag(
    "cfg.ollvm.split",
    "cfg.o.p",
    "OLLVM_SPLIT",
    defaultValue = true,
)
val vaultBlobHex = buildValue(
    "cfg.vault.blobHex",
    "cfg.v.b",
    "CFG_VAULT_BLOB",
)
val vaultKeyHex = buildValue(
    "cfg.vault.keyHex",
    "cfg.v.k",
    "CFG_XSALSA_KEY",
)
val vaultNonceHex = buildValue(
    "cfg.vault.nonceHex",
    "cfg.v.n",
    "CFG_XSALSA_NONCE",
)

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use(keystoreProperties::load)
}

fun signingValue(envKey: String, propertyKey: String): String? {
    return providers.environmentVariable(envKey).orNull?.takeIf { it.isNotBlank() }
        ?: keystoreProperties.getProperty(propertyKey)?.takeIf { it.isNotBlank() }
}

val storeFilePath = signingValue("ANDROID_KEYSTORE_PATH", "storeFile")
val releaseStorePassword = signingValue("ANDROID_KEYSTORE_PASSWORD", "storePassword")
val releaseKeyAlias = signingValue("ANDROID_KEY_ALIAS", "keyAlias")
val releaseKeyPassword = signingValue("ANDROID_KEY_PASSWORD", "keyPassword")
val hasReleaseSigning = listOf(
    storeFilePath,
    releaseStorePassword,
    releaseKeyAlias,
    releaseKeyPassword,
).all { !it.isNullOrBlank() }

android {
    namespace = "com.bookingger.scrabeus.chillyy"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    val defaultBuildNumber = 2
    val defaultVersionName = "2.0"
    val buildNumber = providers.environmentVariable("BUILD_NUMBER").orNull
        ?.toIntOrNull()
        ?: defaultBuildNumber
    val versionNameValue = providers.environmentVariable("APP_VERSION").orNull
        ?.takeIf { it.isNotBlank() }
        ?: defaultVersionName

    defaultConfig {
        applicationId = "com.bookingger.scrabeus.chillyy"
        minSdk = 26
        targetSdk = 35
        versionCode = buildNumber
        versionName = versionNameValue
        multiDexEnabled = true

        externalNativeBuild {
            cmake {
                arguments += "-DCFG_O=${if (enableOllvm) "ON" else "OFF"}"
                arguments += "-DCFG_OF=${if (ollvmFla) "ON" else "OFF"}"
                arguments += "-DCFG_OS=${if (ollvmSub) "ON" else "OFF"}"
                arguments += "-DCFG_OB=${if (ollvmBcf) "ON" else "OFF"}"
                arguments += "-DCFG_OP=${if (ollvmSplit) "ON" else "OFF"}"
                if (!ollvmCCompiler.isNullOrBlank()) {
                    arguments += "-DCMAKE_C_COMPILER=$ollvmCCompiler"
                }
                if (!ollvmCxxCompiler.isNullOrBlank()) {
                    arguments += "-DCMAKE_CXX_COMPILER=$ollvmCxxCompiler"
                }
                if (!ollvmCompilerLauncher.isNullOrBlank()) {
                    arguments += "-DCMAKE_C_COMPILER_LAUNCHER=$ollvmCompilerLauncher"
                    arguments += "-DCMAKE_CXX_COMPILER_LAUNCHER=$ollvmCompilerLauncher"
                }
                if (!vaultBlobHex.isNullOrBlank()) {
                    arguments += "-DCFG_VB=$vaultBlobHex"
                }
                if (!vaultKeyHex.isNullOrBlank()) {
                    arguments += "-DCFG_VK=$vaultKeyHex"
                }
                if (!vaultNonceHex.isNullOrBlank()) {
                    arguments += "-DCFG_VN=$vaultNonceHex"
                }
                cppFlags += "-std=c++17"
            }
        }
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
        }
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(storeFilePath!!)
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )

            if (hasReleaseSigning) {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation(platform("com.google.firebase:firebase-bom:34.15.0"))
    implementation("com.google.firebase:firebase-installations")
    implementation("com.google.firebase:firebase-messaging")
    implementation("com.google.android.gms:play-services-ads-identifier:18.2.0")
    implementation("com.android.installreferrer:installreferrer:2.2")
}

flutter {
    source = "../.."
}
