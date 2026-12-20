# ChaseINGreen Android • Play compliance review

**Registered in the Otis Execution Systems LLC organization.** [ChaseINGreen dashboard](https://play.google.com/console/u/1/developers/7540846783265157027/app/4975186905520813716/app-dashboard). The refreshed inventory shows one Draft for com.otisexecutionsystems.chaseingreen. [Store settings](https://play.google.com/console/u/1/developers/7540846783265157027/app/4975186905520813716/store-settings) shows App. [Pricing](https://play.google.com/console/u/1/developers/7540846783265157027/app/4975186905520813716/paid-app) shows Free. Google Payments merchant setup is required to access the subscription catalog. Gold is planned and disabled in build 18.

## Registration evidence

Google requires [both declarations during app creation](https://support.google.com/googleplay/android-developer/answer/9859152?hl=en). Registration persisted. Neither declaration appears in the pending forms. Do not create a duplicate or resubmit the acknowledgments. The console does not show a separate click record identifying the signer. The following is technical evidence for the owner, not an independent legal determination.

* Developer Program Policies. The release targets API 36. Play billing is gated off. The English copy describes the disabled build. Review authorized financial features, supported countries, app access for reviewers, subscription terms, data handling and account deletion before confirming compliance. Use an ordinary reviewer account with eligible access. Never supply broker secrets or privileged credentials.
* US export. The client uses TLS, Auth0 Android 4.3.1, Android Keystore AES-GCM for pending Robinhood setup, and Tink Android 1.24.0 for Ed25519 signing key generation. The pairing flow sends private signing material to the authenticated service on explicit submission. Verify server custody, permitted destinations, classification and applicable reporting or exceptions with the owner against [BIS encryption controls](https://www.bis.gov/encryption). No legal determination is recorded.

## Data safety and privacy review

The release manifest disables cleartext and backup. Dependency manifests add network state, biometric, fingerprint, billing and a package-specific receiver permission. Permission declarations alone do not establish biometric collection. Check SDK behavior and server logs against [Google's Data safety instructions](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en).

| Data to review | Purpose and transfer | Evidence still required |
| --- | --- | --- |
| Email, Auth0 subject and session | Required for account authentication via Auth0 and OES | Retention, deletion propagation and processor terms |
| Optional broker connection credentials and identifiers | Authenticated AWS enrollment and broker verification | Encryption and rotation, provider access, revocation and deletion |
| Balances, equity, positions, orders and history | Account views and calculations | Storage duration, processing destinations and sharing classification |
| Watchlists, symbols and trade journal | Requested personalization and record keeping | Confirm server retention and deletability |
| Obfuscated account binding and purchase history | Google Play and AWS purchase verification when enabled | Verifier migration, token protection, renewal and revocation proof |
| Request metadata and diagnostics | Service operation and fraud prevention | Confirm actual SDK transmissions, server logs, redaction and retention |

[OES privacy policy](https://otisexecutionsystems.com/privacy) contains an external email deletion request. It does not explicitly describe Google Play. Confirm the link is prominent and usable without signing in. The Android deletion control calls DELETE /me and clears local credentials on confirmation. No live deletion was performed. Confirm Auth0, broker and billing records with the service owner against [account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en).

Suggested addition for website review after service verification

> If you choose Google Play billing, ChaseINGreen uses a purchase token and a pseudonymous account identifier to verify your subscription with Google and apply eligible access to the correct account. Manage renewals in Google Play. Deleting a ChaseINGreen account does not cancel a store subscription. Contact OES to request account deletion. Never include a broker key, login code or purchase token in your message.

## Store forms and testing

Review stock trading and portfolio management under [Financial features](https://support.google.com/googleplay/android-developer/answer/13849271?hl=en). Describe connected account information and local manual order review accurately. No live execution, custody, exchange, advice or automated trading claims. Review applicable broker and crypto functionality and country documentation before selecting final answers. For content rating review the actual finance utility, network access and optional purchases. Confirm any user communication, ads or restricted content against the final build. No IARC rating assigned here.

Use internal testing first. No public rollout. Verify eligible license testers with the service owner. The Gold product chaseingreen_gold accepts only monthly and yearly recurring plans. Verify price, renewal, cancellation, pending payment, restoration, identity conflict, expiration, refund, revocation and offline recovery against [subscription policy](https://support.google.com/googleplay/android-developer/answer/9900533?hl=en). Test that no Gold entitlement activates Auto Trader.

Only a verified eligible transaction and matching refreshed server profile count as paid acceptance. The local internal-role session cannot establish it. Require physical phone and tablet evidence and a sanitized screenshot review before distribution.


## Play Console follow-up

The [App content checklist](https://play.google.com/console/u/1/developers/7540846783265157027/app/4975186905520813716/app-content/overview) shows Advertising ID actioned after saving No. The signed build 18 manifest, code and dependencies examined showed no AD_ID permission or advertising identifier API usage. The change has not been sent for review. Reassess if SDKs change.

Ten other forms need attention. These are separate from the creation declarations. The internal draft preview did not flag all ten as release errors.

* Privacy policy, Ads, Sign in details, Content ratings, Target audience and content
* Data safety, Government apps, Financial features, Health apps, App-level trader status and Terms of Service

The [internal testing draft](https://play.google.com/console/u/1/developers/7540846783265157027/app/4975186905520813716/tracks/4700341024356343486/releases/1/prepare) saved the release name 18 (0.18.0-internal) · 6d29063 and English notes. No AAB has been attached. The three validation errors concern the missing binary, no bundle changes and no eligible upgrade path. Revalidate after attachment. The remaining warning is an empty tester selection. The track is inactive and Copy link is disabled. No rollout or tester invitation.
