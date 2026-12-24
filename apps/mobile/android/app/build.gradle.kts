plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "app.mutation.mutation"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "app.mutation.mutation"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // B-019 : HTTP en clair interdit par défaut. Debug / profil (émulateur 10.0.2.2) l'autorisent ;
        // un APK de test sur réseau local se construit avec ORG_GRADLE_PROJECT_allowCleartext=true (docs/TEST_DEUX_TELEPHONES.md).
        manifestPlaceholders["allowCleartext"] = (project.findProperty("allowCleartext") ?: "false").toString()
    }

    // Clé de test stable (P1-1 de l'audit du 24/12) : sans elle, chaque machine signe avec sa propre clé debug et
    // Android refuse la mise à jour de l'APK. La clé reste HORS du dépôt, fournie par l'environnement.
    val keystorePath = System.getenv("MUTATION_KEYSTORE")
    signingConfigs {
        if (!keystorePath.isNullOrBlank()) create("mutationTest") {
            storeFile = file(keystorePath)
            storePassword = System.getenv("MUTATION_KEYSTORE_PASSWORD")
            keyAlias = System.getenv("MUTATION_KEY_ALIAS") ?: "mutation-test"
            keyPassword = System.getenv("MUTATION_KEYSTORE_PASSWORD")
        }
    }

    buildTypes {
        debug { manifestPlaceholders["allowCleartext"] = "true" }
        findByName("profile")?.apply { manifestPlaceholders["allowCleartext"] = "true" }
        release {
            // Sans clé de test fournie : clé debug de la machine (installation possible, mise à jour non garantie).
            signingConfig = signingConfigs.findByName("mutationTest") ?: signingConfigs.getByName("debug")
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
