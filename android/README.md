# ChaseINGreen Android internal build

This is a native Kotlin/Jetpack Compose internal testing app. It uses the existing ChaseINGreen backend and Auth0 tenant. Manual account registration and participation changes use the authenticated API. Live order placement is disabled. The Google Play purchase flow is prepared but disabled by default until the verified backend, Play products, and license testing are ready.

## Auth0

- Tenant: existing OES tenant; domain `auth.otisexecutionsystems.com`
- Android application: `ChaseINGreen Android`, type Native
- Public Client ID: `Ho10sEkRBLQ4pezBiOmM9dLzjWWKzNGT`
- Existing API audience: `https://myapi.ChaseINGreen.com`
- Allowed Callback and Logout URL: `com.otisexecutionsystems.chaseingreen://auth.otisexecutionsystems.com/android/com.otisexecutionsystems.chaseingreen/callback`
- Google connection: enabled on the new application

The callback URL follows the [Auth0 Android SDK documented pattern](https://github.com/auth0/Auth0.Android/blob/main/README.md). The app uses Auth0 Android SDK 4.3.1 and `SecureCredentialsManager`. Auth0 recommends verified Android App Links over custom schemes for a production release. That migration requires domain association and signed app fingerprints; this internal build uses the unique package-name scheme.

## Build and test

Run ./gradlew :app:testDebugUnitTest :app:assembleDebug with JDK 17 and Android SDK 36.
The Android package is com.otisexecutionsystems.chaseingreen. Preserve the signing identity.
See [AWS contract](AWS-ENDPOINT-CUTOVER.md) and [internal testing](play/PLAY_INTERNAL_READINESS.md).
