# ChaseINGreen Android • Play compliance review

**Draft for the founder. No certification or distribution.** The OES organization account showed no matching listing. The English (US) form was staged for ChaseINGreen, a free app with package com.otisexecutionsystems.chaseingreen. No submission or package reservation was observed. Recheck inventory before submitting once. Keep the existing upload certificate in PLAY_INTERNAL_READINESS.md. Compare it to the Console upload fingerprint separately from the Google app signing fingerprint.

## Two declarations still open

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
