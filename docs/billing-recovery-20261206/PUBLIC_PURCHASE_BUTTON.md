# Latest physical clarification — 2612.6.1 FAILED / submission HOLD

Owner subsequently clarified the screenshot is the newest TestFlight 1.1 (2612.6.1), after compliance declaration, with Free profile and both prices visible. Treat this as FAILED physical acceptance, not an older-build-only issue. Do not request another purchase/test or submit 2612.6.1.

Read-only connected-device inventory at approximately 3:38 PM EST reports Deon's iPhone 1.1 (15), iPhone 15 Pro 1.1 (2612.3.1), and iPhone 13 Pro Max 1.0 (14). The retained 2612.6.1 archive and exported IPA both contain CFBundleVersion 2612.6.1. Recent request agents match older versions. This conflict remains unresolved; it does not invalidate the owner's failure report. No device was installed, relaunched, reauthenticated or reset. The referenced screenshot was not available in the supplied chat attachments or recent Downloads image inventory.

With Free established and products loaded, remaining local gates are purchaseContextReady, current verified session generation, local existing Gold, pending purchase, unfinished delivery, conflicting/unverified purchase evidence, account-check-in-progress, purchasing/restoring/processing state, and a banned Free account. Neither Free presentation nor a price determines these variables. No existing diagnostic captures their full snapshot in the reported binary. Exact failing predicate is NOT established; no claim that adding explanatory text alone resolves purchase initiation.

The narrow display correction is independently verified: 33 focused tests and signed generic-device Release build/1.1 (2612.6.2) archive passed. The new archive is NOT uploaded, installed, submitted or physically accepted. Keep it staged until the gate and build evidence can be resolved.

# Public purchase initiation incident — December 6, 2026

## Confirmed observations and limits

Owner reports public App Store app on mother's phone displaying $14.99 with an inert/faded purchase button and no Apple purchase sheet. This occurs before signed transaction verification. Sandbox policy cannot explain a button that never initiates a purchase.

Production request evidence at 20:22:09 UTC (3:22:09 PM EST) shows ChaseINGreen/14 successfully GET /me (200). No /me/apple-subscription/context or /sync request from build 14 appeared in the bounded 20:20-onward query. Separate 2612.4.2 requests at 20:24 received 200 for context/profile; they must not be attributed to the mother's public build. HTTP logs do not expose the client's Boolean gate or profile body. This is corroborating timing/build evidence, not proof of the exact device identity or exact failed predicate.

App Store Connect currently requires sign-in. Build number 14 was reused extensively in local development; it cannot uniquely establish the public binary's source SHA. The October build-number commit even has a different paywall implementation, so it is not valid to label that tree the exact public binary. Exact public source provenance remains unverified pending the existing ASC record/archive comparison.

## All candidate purchase gates

Source: SubscriptionPaywallView, SubscriptionManager, AppleEntitlementPolicy, AppRefreshCoordinator, APIService.

- Product must be returned by StoreKit; failure/missing products offers Try Loading Products Again. Visible pricing does not alone prove the account binding is ready.
- Authenticated access token and matching current session generation.
- Completed, valid /me profile (Free, not banned, not internal authority, not already Gold).
- Valid UUID appAccountToken from authenticated /me/apple-subscription/context.
- No locally active Gold entitlement, conflicting/unverified existing purchase, unfinished delivery, or Apple pending purchase inviting a duplicate charge.
- No ongoing account check, purchase, Restore, or processing-product operation.
- Purchase manager also uses an operation mutex and fresh authenticated context immediately before Product.purchase. Session is checked again after suspension. A context failure must not open Apple's purchase confirmation.
- Apple confirmation and backend signature/current-status/bundle/product/account verification remain separate steps. No Sandbox allowlist or Admin permission is required for ordinary Production purchase initiation.

## Existing recovery versus new correction

Uploaded 35eef60 / 1.1 (2612.6.1) already contains 19d6250 and df86ba5. The former stops treating no existing receipt as a failed purchase-readiness check and separates recoverable receipt verification errors from account context. The latter supplies active-paywall/foreground bounded recovery rather than one-shot initialization. The manager still performs a final fresh context check; it is not an Admin/Sandbox check and is not removed.

Historical 4d2d99e shows purchaseContextReady being cleared on any unsuccessful receipt sync; that known coupling is repaired in 2612.6.1. It is NOT proven to be the mother's exact public build or the exact trigger of this incident. Do not assert that the duplicate-readiness check caused the reported physical failure without evidence.

2612.6.1 still combined multiple disabled predicates and showed generic/repeated text away from the purchase control. New local correction centralizes their explanation in SubscriptionAccountPresentation.purchaseBlocker, uses that result to disable the button, and displays its actionable reason directly below each monthly/yearly control. It does not relax a gate, finish a transaction early, or grant access. Pending, existing-purchase and conflict cases explicitly avoid a repeat purchase.

The new correction requires a NEW archive/build 1.1 (2612.6.2); the uploaded 2612.6.1 is immutable and must not be described as containing it.

## Validation

33 focused Swift subscription/presentation tests passed, including every disabled state and eligible ordinary Free monthly/yearly behavior. Release build passed with zero compiler errors. This verifies policy/presentation, not StoreKit purchase-sheet behavior on the mother's public binary. 66 backend security/route/review-profile tests passed (two existing datetime deprecation warnings).

## Apple Review policy

The existing Apple Review app identity was resolved uniquely in production as Free, not banned, no administrative override. APPLE_SANDBOX_AUTHORIZED_SUBJECTS was set to exactly that existing subject and the unchanged backend 46551d17631d1d92aa1d8b6c32d61e6e651903ae redeployed as dep-dcasddnlk1mc73bdjs2g, live 20:35:05 UTC. Runtime check: count 1, exact existing-review match true, other synthetic subject denied, Apple configuration ready. Database recheck remains Free, subscription inactive, no override. No transaction was initiated. No subject values/credentials are stored in this report.

Apple signature, owner token, product, bundle, environment and current status still must validate before review Gold. Production transactions remain unrestricted by this test allowlist. Rollback this configuration by clearing the single key and redeploying the same exact billing revision; do not delete subscriptions or mutate customer records.

## Submission decision

NO-GO pending public-binary provenance and purchase initiation verification, final corrected artifact, ASC processing/draft checks and owner submission approval. Existing browser sign-in is the required owner action; no extra Apple Account/device/purchase is requested. Monthly/yearly physical purchase, restore, restart persistence and 15-minute recovery remain unverified. The next owner purchase test remains the consented final public $14.99 subscription test, after an approved corrected release is public.

Expedited review may be requested for a critical billing bug, with the owner's public reproduction (ordinary customer opens Gold, $14.99 shown, Subscribe inert/no sheet). Do not represent the correction as physically verified or submit an expedited claim before the final fix and build are established.
