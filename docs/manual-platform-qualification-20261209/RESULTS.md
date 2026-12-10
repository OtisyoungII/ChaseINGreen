# Manual Aqua platform qualification — December 9, 2026

## Integration defect and correction
The preserved Ready for Review source eda2de2 lacked nine iOS manual/reliability commits: 8b5bd5f, d73ddec, f621cd7, 93da2fa, 13455ce, 3f0d21b, 2bc0326, f273186 and 2a55d87. These were applied without conflicts on repair/manual-platform-qualification-20261209, producing c6afc3d. Prior release branches, canonical dirty worktrees and the frozen AWS qualification candidate were not changed. Existing uncommitted execution UI work remains in its original worktree and was not silently imported.

Restored behavior includes canonical UUID binding, optional protection and broker-minimum initialization, manual independence from inactive copy configuration, owner-manual quantity policy, bounded review wait, exact durable status recovery and draft preservation. Existing billing and public entitlement policy implementations remain unchanged.

## Backend scope and evidence
Backend source 0cd1515b852269011e88500ac99f8a44ab5fe85d includes e8fe491 Aqua corrections. No backend change or deployment in this qualification. Tests used environment stripped of inherited secrets, DATABASE_URL=sqlite://, existing synthetic fixtures and injected broker transports. No production account/credential access or real broker mutation.
- 88 tests: owner manual entry, invalid input, ticket-status recovery, combined SL/TP, related-position protection and durable intent status.
- 126 tests: manual position management, ticket lifecycle, batch management, confirmation limits and existing financial-history corrections.
- 104 selected Swift tests: manual actions/recovery, Aqua protection, customer/entitlement policies.
These are local tests, not broker-confirmed acceptance. Financial-history fixture tests do not prove current Aqua production fills were imported.

## macOS
Native macOS target initially failed due to unconditional UIKit imports. Subsequent compilation exposed mobile-only text input, navigation toolbar placement and full-screen presentation APIs in shared views. Platform adapters retain mobile behavior and use existing desktop window, keyboard and presentation behavior; no transaction state, route, entitlement or execution policy changes. Native credential draft privacy cover retains foreground expiry and covers content on application deactivation.

Authentication remains unqualified on a physical native session. Existing Auth0 macOS callback is allowed; corresponding logout callback is absent. No dashboard configuration changed. Requires explicit approval to add the exact existing macOS callback to Allowed Logout URLs, followed by login/logout verification; no domain, client ID or audience replacement.

## Owner acceptance sequence — after approved installation, not requested yet
1. On each platform, sign into the existing owner account; select Aqua317960 and verify exact account/connection, instrument, position quantities and timestamps. Switch accounts and return; never substitute identity.
2. Prepare owner-selected BUY and SELL and native Limit/Stop tickets without submission; optional SL/TP, quantity validation and explicit confirmation must work. Check iPad split-window and desktop resizing without resetting identity or review.
3. Owner explicitly chooses and confirms each live test independently. Verify entry against broker ID/state; then protection amendment, partial close with exact fill/remaining quantity, and full close. No predetermined trade or quantity.
4. For an owner-confirmed pending order, verify native pending state, amendment and cancellation; concurrent fill remains unresolved until independently reconciled.
5. Confirm exact fills, costs and realized P/L reach History, Journal and Calendar without duplicates. Distinguish unknown values from zero. Verify balances/equity against contemporaneous broker evidence.
6. Background/reopen or interrupt a review; recover the existing durable operation without automatically resending. Never deliberately interrupt a live submission solely for testing without owner approval.
7. Native macOS login/logout and account isolation require independent acceptance; shared Swift tests and generic iOS compilation are not desktop or iPad physical acceptance.

## Subscription qualification item (separate)
Apple compatibility audit is accepted and closed. Production and Sandbox App Store Server Notification URLs are unset. Record as subscription lifecycle coverage gap; existing transaction verification is unchanged. Adding endpoints requires separate approval, not a trading prerequisite. Preserve iOS1.1 Ready for Review and build2612.9.1; no submission, replacement, release or upload.

Automation remains OFF. No deployment, installation, grant modification, infrastructure/DNS change or broker transaction authorized by these results.

## Final local results
Both final generic iOS/iPadOS Debug and native macOS Debug compile successfully with zero compiler errors. Native macOS normally signed development build also succeeds, team525SRF9A35 and bundlecom.APLDEVO.ChaseINGreen verified. The shared sandbox entitlement now includes outgoing network access, required for desktop API/authentication; app sandbox remains enabled.

Unsigned compile artifact launch reached login but restore waited inside SecItemCopyMatching (bounded local stack sample). The normally signed build instead reaches OES Secure Login after restore. Its button initiates login, but no completed Auth0 screen/return or authenticated account session was established during this check. Do not classify this as authentication PASS or infer the logout allowlist caused login initiation behavior. Authenticated desktop charts, management, resize/account switching and broker data remain open. No credentials were removed or reset. No native trade was submitted.

Generic iOS target covers device families1,2,7; it is not physical iPad/iPhone acceptance. No new device installation, App Store upload or submission. The public release remains eda2de2/build2612.9.1 untouched. Automation remains OFF. Full product operational readiness: NO-GO pending authentication and owner-controlled broker acceptance.
