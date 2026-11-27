allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Custom build directory for root project
val newBuildDir = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.set(newBuildDir)

// Custom build directories for subprojects
subprojects {
    val newSubprojectBuildDir = newBuildDir.dir(project.name)
    project.layout.buildDirectory.set(newSubprojectBuildDir)
}

// Some Flutter plugins (e.g. geocoding_android) still compile against API 33,
// but their AndroidX dependencies require 34+. Force a modern compileSdk.
subprojects {
    plugins.withId("com.android.library") {
        extensions.configure<com.android.build.api.variant.LibraryAndroidComponentsExtension>("androidComponents") {
            finalizeDsl {
                it.compileSdk = 36
                // AGP 9 + builtInKotlin=false doesn't register src/main/kotlin for plugins.
                it.sourceSets.getByName("main").java.srcDir("src/main/kotlin")
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
