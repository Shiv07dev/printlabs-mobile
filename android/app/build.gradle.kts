import groovy.json.JsonSlurper


plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    buildFeatures {
        resValues = true
    }
    namespace = "com.printlabs.mobile"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        val configuredApplicationId = providers.gradleProperty(
            "PRINTLABS_APPLICATION_ID"
        ).getOrElse("com.printlabs.app")
        applicationId = configuredApplicationId

        minSdk = maxOf(23, flutter.minSdkVersion)
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        val environmentPushResources = mapOf(
            "google_app_id" to "PRINTLABS_FIREBASE_APP_ID",
            "gcm_defaultSenderId" to "PRINTLABS_FIREBASE_SENDER_ID",
            "google_api_key" to "PRINTLABS_FIREBASE_ANDROID_API_KEY",
            "project_id" to "PRINTLABS_FIREBASE_PROJECT_ID"
        ).mapValues {
            providers.environmentVariable(it.value)
                .orNull?.trim().orEmpty()
        }

        // The downloaded Android client config is safe to keep locally.
        // Service-account private keys must never be placed in the app.
        val firebaseConfig = file("google-services.json")
        val pushResources = if (firebaseConfig.isFile) {
            val root = JsonSlurper().parse(firebaseConfig) as Map<*, *>
            val projectInfo = root["project_info"] as? Map<*, *>
                ?: error("Invalid Firebase Android project_info.")
            val clients = root["client"] as? List<*> ?: emptyList<Any>()
            val client = clients.filterIsInstance<Map<*, *>>().singleOrNull {
                val info = it["client_info"] as? Map<*, *>
                val androidInfo = info?.get("android_client_info") as? Map<*, *>
                androidInfo?.get("package_name") == configuredApplicationId
            } ?: error("google-services.json has no unique Android client for $configuredApplicationId.")
            val info = client["client_info"] as? Map<*, *>
            val apiKeys = client["api_key"] as? List<*>
            val apiKey = apiKeys?.filterIsInstance<Map<*, *>>()?.firstOrNull()
            mapOf(
                "google_app_id" to info?.get("mobilesdk_app_id").toString(),
                "gcm_defaultSenderId" to projectInfo["project_number"].toString(),
                "google_api_key" to apiKey?.get("current_key").toString(),
                "project_id" to projectInfo["project_id"].toString()
            ).mapValues { it.value.takeUnless { value -> value == "null" }.orEmpty() }
        } else environmentPushResources

        if (firebaseConfig.isFile || pushResources.values.any { it.isNotEmpty() }) {
            require(pushResources.values.all { it.isNotEmpty() }) {
                "Firebase config is incomplete. Use the matching google-services.json or set all four PRINTLABS_FIREBASE Android options."
            }

            pushResources.forEach { (name, value) ->
                require(value.matches(Regex("[A-Za-z0-9:_-]+"))) {
                    "Invalid Firebase resource: $name"
                }

                resValue("string", name, value)
            }
        }
    }

    val releaseStore =
        providers.environmentVariable("PRINTLABS_KEYSTORE").orNull

    if (releaseStore != null) {
        signingConfigs.create("production") {
            storeFile = file(releaseStore)

            storePassword = providers.environmentVariable(
                "PRINTLABS_KEYSTORE_PASSWORD"
            ).get()

            keyAlias = providers.environmentVariable(
                "PRINTLABS_KEY_ALIAS"
            ).get()

            keyPassword = providers.environmentVariable(
                "PRINTLABS_KEY_PASSWORD"
            ).get()
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("production")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(
            org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11
        )
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("com.google.firebase:firebase-messaging:24.1.2")
}
