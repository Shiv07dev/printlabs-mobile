
plugins {
    id("com.android.application") apply false
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory.dir("../../build").get()

rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory =
        newBuildDir.dir(project.name)

    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    val libraryProject = this

    pluginManager.withPlugin("com.android.library") {
        libraryProject.extensions
            .getByType(
                com.android.build.api.variant.LibraryAndroidComponentsExtension::class.java
            )
            .finalizeDsl { android ->
                android.compileSdk = maxOf(android.compileSdk ?: 0, 36)
            }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
