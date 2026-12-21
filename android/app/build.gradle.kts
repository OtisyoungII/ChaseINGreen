plugins {
    id("com.android.application") version "8.13.2"
    id("org.jetbrains.kotlin.android") version "2.2.21"
    id("org.jetbrains.kotlin.plugin.compose") version "2.2.21"
}

fun setting(name: String, fallback: String = "") =
    providers.gradleProperty(name).orElse(providers.environmentVariable(name)).orElse(fallback).get()

val authDomain = setting("CHASE_ANDROID_AUTH0_DOMAIN", "auth.otisexecutionsystems.com")
val authClient = setting("CHASE_ANDROID_AUTH0_CLIENT_ID", "Ho10sEkRBLQ4pezBiOmM9dLzjWWKzNGT")
val authAudience = setting("CHASE_ANDROID_AUTH0_AUDIENCE", "https://myapi.ChaseINGreen.com")
val apiBase = "https://api.otisexecutionsystems.com/chaseingreen"
val goldProductId = "chaseingreen_gold"
val purchasesEnabled = setting("CHASE_ANDROID_PLAY_PURCHASES_ENABLED", "false") == "true"
val uploadKeystore = providers.environmentVariable("CHASE_PLAY_UPLOAD_KEYSTORE").orNull
val uploadStorePassword = providers.environmentVariable("CHASE_PLAY_UPLOAD_STORE_PASSWORD").orNull
val uploadKeyPassword = providers.environmentVariable("CHASE_PLAY_UPLOAD_KEY_PASSWORD").orNull
val uploadKeyAlias = providers.environmentVariable("CHASE_PLAY_UPLOAD_KEY_ALIAS").orNull
val uploadSigningReady = listOf(uploadKeystore, uploadStorePassword, uploadKeyPassword, uploadKeyAlias)
    .all { !it.isNullOrBlank() }
require(authDomain.matches(Regex("[a-zA-Z0-9.-]+")))
require(authClient.isEmpty() || authClient.matches(Regex("[a-zA-Z0-9_-]+")))
require(authAudience.startsWith("https://"))
require(apiBase.startsWith("https://") && !apiBase.endsWith("/"))

android {
    namespace = "com.otisexecutionsystems.chaseingreen"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.otisexecutionsystems.chaseingreen"
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        minSdk = 26
        targetSdk = 36
        versionCode = 19
        versionName = "0.19.0-internal"
        manifestPlaceholders["auth0Domain"] = authDomain
        manifestPlaceholders["auth0Scheme"] = applicationId!!
        mapOf("AUTH_DOMAIN" to authDomain, "AUTH_CLIENT" to authClient,
            "AUTH_AUDIENCE" to authAudience, "API_BASE" to apiBase,
            "GOLD_PRODUCT_ID" to goldProductId).forEach { (key, value) ->
            buildConfigField("String", key, "\"$value\"")
        }
        buildConfigField("boolean", "PLAY_PURCHASES_ENABLED", purchasesEnabled.toString())
        buildConfigField("boolean", "DISCOVER_ACCEPTANCE", (providers.gradleProperty("discoverAcceptance").orNull == "true" && !purchasesEnabled).toString())
    }
    testOptions { unitTests.isIncludeAndroidResources = true }
    buildFeatures { compose = true; buildConfig = true }
    signingConfigs {
        if (uploadSigningReady) {
            create("playUpload") {
                storeFile = file(requireNotNull(uploadKeystore))
                storePassword = uploadStorePassword
                keyAlias = uploadKeyAlias
                keyPassword = uploadKeyPassword
                storeType = "PKCS12"
            }
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    buildTypes {
        getByName("release") {
            isMinifyEnabled = false
            if (uploadSigningReady) signingConfig = signingConfigs.getByName("playUpload")
        }
    }
}

tasks.matching { it.name == "bundleRelease" }.configureEach {
    doFirst {
        check(uploadSigningReady) { "Play upload signing configuration is required for release bundles" }
        check(file(requireNotNull(uploadKeystore)).isFile) { "Play upload keystore is missing" }
    }
}

kotlin { jvmToolchain(17) }

dependencies {
    implementation("androidx.activity:activity-compose:1.10.1")
    implementation("androidx.lifecycle:lifecycle-viewmodel-compose:2.8.7")
    implementation(platform("androidx.compose:compose-bom:2025.05.01"))
    implementation("androidx.compose.material3:material3")
    implementation("com.auth0.android:auth0:4.3.1")
    implementation("com.google.crypto.tink:tink-android:1.24.0")
    implementation("com.android.billingclient:billing-ktx:8.3.0")
    androidTestImplementation(platform("androidx.compose:compose-bom:2025.05.01"))
    androidTestImplementation("androidx.compose.ui:ui-test-junit4")
    androidTestImplementation("androidx.test:runner:1.7.0")
    androidTestImplementation("androidx.test.ext:junit:1.3.0")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
    testImplementation("org.robolectric:robolectric:4.14.1")
    testImplementation("androidx.compose.ui:ui-test-junit4")
    debugImplementation("androidx.compose.ui:ui-test-manifest")
}
