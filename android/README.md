# ChaseINGreen Android internal build

This is a native Kotlin/Jetpack Compose internal testing app. It uses the existing ChaseINGreen backend and Auth0 tenant. Broker mutations and automated trading are absent. The Google Play purchase flow is prepared but disabled by default until the verified backend, Play products, and license testing are ready.

## Auth0

- Tenant: existing OES tenant; domain `auth.otisexecutionsystems.com`
- Android application: `ChaseINGreen Android`, type Native
- Public Client ID: `Ho10sEkRBLQ4pezBiOmM9dLzjWWKzNGT`
- Existing API audience: `https://myapi.ChaseINGreen.com`
- Allowed Callback and Logout URL: `com.otisexecutionsystems.chaseingreen://auth.otisexecutionsystems.com/android/com.otisexecutionsystems.chaseingreen/callback`
- Google connection: enabled on the new application

The callback URL follows the [Auth0 Android SDK documented pattern](https://github.com/auth0/Auth0.Android/blob/main/README.md). The app uses Auth0 Android SDK 4.3.1 and `SecureCredentialsManager`. Auth0 recommends verified Android App Links over custom schemes for a production release. That migration requires domain association and signed app fingerprints; this internal build uses the unique package-name scheme.

At initial physical testing Auth0 returned `invalid_request`: the Android client was not authorized to access the ChaseINGreen API resource server. In the Auth0 dashboard, the new Android application's **API Access** tab must grant **User-delegated Access** to **ChaseINGreen API**. No Client Access or Apple application change is needed.

## Build and test

From this directory run `gradlew.bat :app:assembleDebug`. The APK is `app/build/outputs/apk/debug/app-debug.apk`. The default API URL is the one used by the shipped Apple client; `CHASE_ANDROID_API_BASE_URL` is a Gradle property for a future approved AWS endpoint. Never put an Auth0 client secret or customer token in Gradle properties.

Current physical test coverage: APK installs and launches on Motorola moto g play (2023); the new iOS bull-and-bear icon and branded login screen render; the Auth0 callback returns an error to the app. A successful Google login, account data, session restoration, logout, and dashboard screens remain unverified until the Android client's user-delegated API grant is enabled and the owner signs in.

The isolated Play preparation branch includes a signed release AAB and a backend-verified billing flow behind a default-off build flag. See [Play internal readiness](play/PLAY_INTERNAL_READINESS.md) and the [store listing draft](play/STORE_LISTING_EN_US.md). The existing Auth0 API access issue above still blocks signed-in internal testing.
