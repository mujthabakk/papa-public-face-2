import java.util.Properties
import java.io.FileReader

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")   // replaces apply from: "$flutterRoot/…"
    id("com.google.gms.google-services")      // FlutterFire
}

val localProperties = Properties().apply {
    val localPropsFile = rootProject.file("local.properties")
    if (localPropsFile.exists()) FileReader(localPropsFile, Charsets.UTF_8).use { load(it) }
}

val flutterRoot: String = localProperties.getProperty("flutter.sdk")
    ?: throw GradleException("Flutter SDK not found. Define location with flutter.sdk in local.properties")

val flutterVersionCode = (localProperties["flutter.versionCode"] ?: "1").toString().toInt()
val flutterVersionName = (localProperties["flutter.versionName"] ?: "1.0").toString()


android {
    namespace = "com.papabear.userapp"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
        // Needed by flutter_local_notifications.
        isCoreLibraryDesugaringEnabled = true
    }

  

    sourceSets["main"].java.srcDir("src/main/kotlin")

    // AGP ignores dot-files in assets by default ("._*" pattern), which drops
    // flutter_assets/.env and makes dotenv.load() crash at startup.
    androidResources {
        ignoreAssetsPattern = "!.svn:!.git:!.ds_store:!*.scc:!CVS:!thumbs.db:!picasa.ini:!*~"
    }

    signingConfigs {
        create("release") {
            storeFile = rootProject.file("papabear.keystore")
            storePassword = "papabear"
            keyAlias = "1"
            keyPassword = "papabear"
        }
    }

    defaultConfig {
        applicationId = "com.papabear.userapp"
        minSdk = 24
        targetSdk = 36
        versionCode = flutterVersionCode
        versionName = flutterVersionName

    }

    buildTypes {
        getByName("release") {
        
 isMinifyEnabled = false
            isShrinkResources = false
            // Use the release ore when present; otherwise fall back to the debug key.
            signingConfig = if (rootProject.file("papabear.keystore").exists())
                signingConfigs.getByName("release")
            else
                signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11)
    }
}

flutter {
    source = "../.."
}

dependencies {
        implementation(platform("com.google.firebase:firebase-bom:33.5.0"))
    implementation("com.google.firebase:firebase-analytics")
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    
}

/* ----------------------------------------------------------
   Patch: supply missing namespace to pusher_channels_flutter
   ---------------------------------------------------------- */
// subprojects {
//     afterEvaluate {
//         if (name == "pusher_channels_flutter") {
//             // Correctly apply the 'namespace' property to the 'android' extension
//             // The type of the 'android' extension in a library is 'LibraryExtension'.
//             configure<com.android.build.gradle.LibraryExtension>("android") {
//                 if (namespace.isNullOrEmpty()) {
//                     namespace = "com.pusher.channels_flutter"
//                 }
//             }
//         }
//     }
// }