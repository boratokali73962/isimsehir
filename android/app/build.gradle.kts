import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// Yayın imza anahtarı bilgileri android/key.properties dosyasından okunur (bu dosya GitHub'a gönderilmez).
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.example.isim_sehir"
    compileSdk = 36 
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "de.esiyas.isimsehir" // Play Store paket adı: yayından sonra DEĞİŞTİRİLEMEZ
        minSdk = flutter.minSdkVersion // Nearby Connections için önerilen minimum SDK
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String?
        }
    }

    buildTypes {
        getByName("release") {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            // key.properties varsa gerçek anahtarla imzala. Yoksa aşağıdaki kontrol yayın derlemesini durdurur.
            signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")
        }
    }
}

// Yayın (release) derlemesi key.properties olmadan yapılmasın: Play Console deneme anahtarıyla imzalı dosyayı reddeder.
gradle.taskGraph.whenReady {
    val releaseBuild = allTasks.any { it.name.contains("Release") }
    if (releaseBuild && !keystorePropertiesFile.exists()) {
        throw GradleException(
            "android/key.properties bulunamadı! Yayın dosyası gerçek imza anahtarıyla imzalanamaz. " +
                "key.properties ve .jks dosyasını yerine koyup tekrar dene."
        )
    }
}

flutter {
    source = "../.."
}
