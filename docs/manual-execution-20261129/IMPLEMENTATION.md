# Local account-scoped manual execution recovery

Scope: code and mocks only. No deployment, installation, enrollment, migrations or live broker calls. Complete manual execution is the product requirement; emergency management is only its six-action subset.

## Implemented locally

- Existing request compiler now permits exact-account management while preserving the original first-acceptance OPEN/PENDING account restriction. Separate offline ticket compiler reuses the same wire validation for account-scoped market/limit/stop and pending amendment; it does not grant entry transport.
- Admin-only manual context/preview/confirm/reconcile routes resolve owner, canonical account, native account, official connection mode, active binding, expiry/fingerprint and current server Admin state. No fallback account or legacy co-auth.
- Manage SL, TP, entry-price break-even, exact partial/full close and pending cancellation. Native trailing disabled. Stop removal/widening prohibited. Only supplied SL/TP field changes; other protection independently compared.
- Global `MATCH_TRADER_MANUAL_MANAGEMENT_ENABLED` defaults false. Existing intake's `trade_authorized=false` remains unchanged. Server-retained, fingerprint-bound `manual_management_capabilities` must independently qualify the exact operation. No grant/enable/enroll endpoint was added. Unknown capability cannot enable a control.
- Durable existing intent CAS consumes exact confirmation before HTTP. Account boundary lock serializes intents on PostgreSQL; unresolved execution blocks a new manual action. No retry after timeout or restart. Fixed-origin existing transport, bounded response, no redirect or credential logging.
- Fresh readback uses existing material/protection and unique closure-slice verification. Missing realized costs remain unresolved. Cancel acknowledgement plus fresh absence and unchanged positions required; ambiguous cancel never infers success from absence. One compact material `broker_truth_events` readback per intent, no research archive or ML event dependency.
- Same Broker Room carousel and account surface, explicit buttons and confirmation screen; session/account guards suppress delayed results. Background/dismiss cancels UI tasks, expires visible confirmation; unresolved intents recover through context reads. Confirm request disables automatic auth-refresh retries. No timers or polling.
- Existing Aqua market-entry sheet now has official account-scoped PREVIEW ONLY mode, including exact quantity validation, SL/TP, pending limit/stop and amendment review. It does not invoke the legacy sender, ML sizing or Observer. Generic-account modeled dollar risk/margin remain UNAVAILABLE; no live entry button is supplied by the preview.

## Isolation and retained work

Backend uses existing clean production-derived worktree on `repair/account-scoped-manual-management-20261129`; canonical backend dirty work untouched. iOS uses `repair/manual-management-ui-20261129`, preserving all pre-existing dirty/untracked work. Pre-edit hashes/patches: `/Users/otisyoung/Documents/Codex/manual-management-preservation-20261129`. Package manifest and regression register are staged only for this repair's additions, not their pre-existing changes.

## Remaining acceptance / release blockers

No claim of complete live execution across all providers. Matrix identifies actual missing adapters and restrictions. Manual account grants, exact credential write permissions, minimum protection restrictions, generic-account risk/economics, provider compatibility and live acceptance remain unqualified. No grants were changed. Supervised first-acceptance policy stays separate.

SQLite tests establish local behavior, not PostgreSQL multi-process concurrency. Before any live activation, qualify existing schema/transaction semantics on disposable PostgreSQL and validate exact release compatibility. No migration or production operation authorized here.

Physical acceptance NOT PERFORMED. After separately authorized install, verify: selected account → explicit management → current-state read; six visible controls with accurate disabled reasons; ticket preview with canonical/native/connection identity; account-switch/background stale-response rejection; confirmation cancellation; unresolved response recovery; Free/Gold/Secret denial of Admin emergency mode. No live submit in physical UI acceptance. Existing Gold/customer trade functionality is not removed or reclassified by this Admin qualification mode.

Other providers' contracts are inventoried, not replaced. No new broker credentials, workers, services, databases or infrastructure introduced.

## Verification results — local only

- Backend: 282 tests passed in 10.64s across manual management, management bridge, official contracts, handoff, CFD admission, Kraken foundation/preview, Robinhood execution and IBKR readiness. Transport mocked; SQLite fixture databases only. Duplicate confirmation race, restart/no-retry, outage, expired/revoked credentials, Admin downgrade, wrong owner/account/connection, absent vs unavailable, SL/TP preservation, cancellation/fill race and material readback persistence covered.
- iOS: 27 focused authorization/account-context/manual-management tests passed; zero failures.
- Canonical `ChaseINGreen` Debug build for Otis’s selected iPhone destination `00008130-000158A20109001C`: BUILD SUCCEEDED. One AppIntents metadata extraction warning (no AppIntents framework); no compiler errors. No installation performed.
- Pre-existing tracked/untracked file hashes checked: no deletions; only the scoped source/docs/manifest files changed. No unrelated dirty source staged.
- Diff whitespace checks passed. Source reviewed for fixed-origin routing, no live enabling configuration, no credential content and no automatic retry. PostgreSQL concurrency and physical UI acceptance remain explicitly unverified.

Logs retained locally: `/tmp/manual-broad-tests.log`, `/tmp/manual-swift-tests.log`, `/tmp/chase-manual-debug.log`.
