# Google Play internal testing readiness

## Registration values

`applicationId`: `com.otisexecutionsystems.chaseingreen` (also Android namespace).
Name `ChaseINGreen`; English (United States); App; Free with optional Gold subscriptions. The package ID must not change after Play registration.

## Artifact and signing

Run `android/play/build-signed-internal.ps1` on the Razer. It loads the user-scoped DPAPI-encrypted password and PKCS12 upload key from `%USERPROFILE%\.chaseingreen\play-signing`, then creates `android/app/build/outputs/bundle/release/app-release.aab`. Both secret files stay outside the repositories. Back up the upload key and password securely; DPAPI ciphertext alone will not restore on another Windows profile. Use Google Play App Signing with this as the upload key. Compare Play's upload certificate fingerprint with the recorded local fingerprint before uploading. Use the version code in app/build.gradle.kts and record the full Git commit and signed artifact SHA-256.

Upload certificate SHA-256: `AB:DB:9B:8D:88:8A:63:59:FB:A0:38:9A:07:48:09:5A:B7:2D:B3:47:3C:AA:0C:81:25:64:10:3C:42:1D:CD:60`.

## Gold integration gate

The Play subscription product ID is `chaseingreen_gold` with base plans `monthly` and `yearly`. Prices and availability must be configured in Play Console. The current release defaults `CHASE_ANDROID_PLAY_PURCHASES_ENABLED=false`; the screen therefore does not launch purchases. Once the backend research branch is reviewed and deployed with schema migration, configure an existing secure backend environment with `GOOGLE_PLAY_SERVICE_ACCOUNT_FILE`, `GOOGLE_PLAY_BINDING_SECRET`, `GOOGLE_PLAY_TOKEN_FERNET_KEY`, and explicit `GOOGLE_PLAY_TEST_AUTHORIZED_SUBJECTS` for license testers. Do not put a service-account JSON or secrets in Git or the Android app. Verify the exact Google Play API permission for the service account. The backend must verify subscription state, product, base plan, expiry, acknowledgement, and obfuscated Auth0 identity before granting Gold. The Android app must then be rebuilt with `CHASE_ANDROID_GOLD_PRODUCT_ID=chaseingreen_gold` and the purchase flag enabled. Exercise license testing and purchase restore before any broader distribution. Apple entitlements retain their own verification path.

## Internal test checklist

1. Use the registered ChaseINGreen draft only. Play App Signing is in use. After first upload verify the upload fingerprint against the existing OES upload key. Do not replace the separate Play app signing key.
2. Verify Auth0 and test sign-in and read-only API views on a physical Android device. Preserve existing Apple clients and Auth0 audience.
3. Confirm the in-app privacy link and account deletion flow, and review whether the existing web privacy page is a sufficiently prominent external deletion request resource. Clarify Auth0 identity deletion and subscription cancellation after app account deletion.
4. Finish Data safety inventory for Auth0, backend, Play Billing, financial account data, diagnostics, retention, and any SDK transmission. The production privacy page currently mentions Apple but not Google Play explicitly; update its disclosures before enabling Play subscriptions.
5. Owner reviews the Financial features declaration, likely including stock trading and portfolio management for the current read-only portfolio views; confirm actual feature classification and any required documents. Review export compliance for TLS/authentication encryption.
6. Produce real-device screenshots and compliant listing assets, then create an internal track with a small explicit tester list. Upload the signed AAB only after owner review. Do not select production or public testing tracks.
7. Test installation, sign-in, account views, account deletion, Gold state fail-closed behavior, and crash-free startup. When billing is enabled, add purchase, pending, renewal, refund, hold, restore, and cross-account misuse cases.

## Data safety working inventory (owner to verify in Console)

| Data | Observed purpose / destination | Play form review |
| --- | --- | --- |
| Email and Auth0 subject | Authentication and account display through Auth0 and existing API | Personal info; account management; sharing with authentication provider |
| Portfolio balances, broker account labels/status | Read-only existing backend views | Financial info; verify collection, storage, and transmission declarations |
| Watchlists and symbols | Existing backend views | App activity or user content classification |
| Play purchase token and obfuscated account ID | Billing verification through Google Play and existing API | Purchase history and identifiers; do not disclose raw token |
| IP address, request timing, diagnostics | Backend / provider operational logs per privacy policy | Confirm exact retention, SDK behavior, and any diagnostics sharing |

The base app declares INTERNET. The merged release also includes network state, biometric and fingerprint permissions, Play billing and a package-specific receiver permission. Backup and cleartext traffic are disabled. See [the evidence review](PLAY_COMPLIANCE_REVIEW.md). Review merged SDK behavior and actual backend data flows before certifying any Data safety answers. The current privacy URL is public and has an account-deletion section, but the external deletion path should be reviewed for prominence, Auth0 identity handling, and subscription cancellation instructions.

## Current status

The owner-scoped API session was verified on a Motorola. The OES Console lists the package as Draft. See [registration and track evidence](PLAY_COMPLIANCE_REVIEW.md). Purchases remain disabled until server verification, Play products and license tests pass.
