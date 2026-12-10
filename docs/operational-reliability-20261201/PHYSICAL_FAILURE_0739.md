# December 1, 07:38–07:39 EST physical failure investigation

## Acceptance and provenance

Physical acceptance remains OPEN/FAILED. All five supplied screenshots were inspected. The BTCUSD indicator crash repair has NOT received physical acceptance. No new installation, deployment, grant change or broker mutation was performed during this investigation.

Installed artifact: iOS 8b5bd5f39fb062e9f93061c29c39a23bd2e54a20, 1.1 (15), com.APLDEVO.ChaseINGreen, installed in place on Otis's iPhone 15 Pro. Signed artifact provenance and receipts are in physical-session/installed-provenance.json. Version/build alone is not a source SHA. The current canonical checkout contains additional unrelated work and is not the installed artifact.

Read-only Render deployment lookup: production c51f06d9066bf1ceb129e1d334f080919c7f6c2c. Consolidated backend 8b37c0b76e57de4499333a60473b963339b96b89 remains undeployed.

## Confirmed evidence and causes

- 07:38:11 EST: account Sync returned HTTP 200 in 3,034 ms; roster and positions were requested afterward. The screenshot's running/cooling-down message is a local coordinator refusal, not evidence that this successful request failed. Installed UI conflates concurrent work and a freshness cooldown. Automatic full Sync is selected-account/foreground bounded at 90 seconds; it is not continuous position monitoring.
- 07:38:53 through 07:39:17: XAUUSD candles repeatedly returned 429 across 15m and 1h. Quote and Pre-Trade responses returned 200; neither proves usable market evidence. Cancellation appears at 07:39:23. Request timeline is sanitized in physical-session/0739-request-timeline.json.
- Reproduced in both production-derived source and candidate 8b37c0b: passive reads compare ALL recent requests, including completed manual Sync/management reads, against the four-passive-read allowance. Thus successful manual reads can block a first chart request even when passive capacity was not consumed. Correction separately counts tagged passive reads while preserving the twenty-total and endpoint limits, legacy conservative accounting, provider cooldowns and accepted transaction reservations.
- Historical app logging retained status 429 but discarded its rejection category. The exact historical split between provider HTTP 429, local account/endpoint budget and lease denial is UNPROVEN. Do not label the historical responses as confirmed provider throttling. Safe allowlisted failure-category logging is added for subsequent verification; no credential/body logging.
- MarketDetail starts quote, candles and enrichment concurrently and repeats these on timeframe changes. A failed empty candle response leaves the chart's own loading presentation visible. Local repair coalesces a same-timeframe in-flight load, bounds repeated failures across timeframes, fences stale responses, shows an explicit failure, and waits for current-generation quote/candle evidence before one enrichment request. No infinite retry loop or new background worker.
- The backend's fallback Pre-Trade scoring still emits a grade/market narrative without confirmed market evidence. This can produce unsupported low/choppy grades. Local repair returns unavailable/null grade with no directional/level claim; the iOS card also suppresses legacy grades when evidence is unavailable. This is a data-quality state, not a trade recommendation.
- XAUUSD requests carry provider=match_trader and the selected canonical account; no GC=F substitution appears in these requests. The header derives a public analytical alias and incorrectly shows GC=F. Local display correction uses the exact broker instrument. Executable broker pricing must never use a futures proxy.
- Badge text is compressed into a horizontal capsule row. Local adaptive grid and multiline rounded labels address this narrow layout defect; physical readability remains pending.
- ATR/VWAP and AI Levels require valid underlying candles/quote evidence. Unlimited entitlement is not evidence availability. UI now states that distinction. No invented indicators or levels.

## Resource evidence

Incident runtime logs reported approximately 457.5 MiB RSS, 14–15 threads, 6–16 tasks, database checked-out 0–4 and zero reported sync backlog. This is ABOVE the 448 MiB operating ceiling. IBKR upload requests continued returning 200; this is continuity evidence, not proof that every IBKR account is fresh. No Windows Gateway access. No claim that these local repairs reduce production memory.

## Local correction qualification

Canonical physical-iPhone Debug build: succeeded, no compiler errors; no installation.
Focused Swift evidence/refresh/indicator tests: 29 passed (SwiftPM unhandled-source warnings remain).
Isolated backend export based on 8b37c0b plus only this repair: 190 tests passed, two test-fixture utcnow deprecation warnings.
Real disposable PostgreSQL 18 admission/reservation suite plus budget regressions: 17 passed; cluster shut down. Additional focused admission tests: 15 passed. These are synthetic non-mutating qualification, not provider or physical acceptance.

The isolated iOS export reapplies only this repair on 8b5bd5f. Pre-existing card presentation and candle timestamp edits were not indiscriminately included. Canonical source/index/branches were not replaced or reset.

## Deployment recommendation and outstanding work

Do NOT deploy 8b37c0b alone as a resolution of these screenshots: its useful coalescing, bounded waiting and persistence repairs are necessary, but the passive accounting bug remains in that exact candidate. Recommend a superseding paired backend/iOS candidate after isolated build qualification. Nullable Pre-Trade grade requires the compatible iOS decoder; do not deploy that response change ahead of compatible clients without version gating. This compatibility constraint is a release blocker, not permission to bypass it.

No deployment is authorized. Physical chart/provider acceptance, live foreground monitoring cadence and sustained RSS below 448 MiB remain open. The retained/full-account 90-second refresh is not adequate evidence of continuous profit-giveback monitoring. A measured account-scoped quote/position refresh cadence must fit the actual provider budget and yield to accepted management transactions; increasing rate limits or polling every account is not an acceptable substitute.

Once an exact compatible release is approved and installed: test XAUUSD chart availability and instrument label; observe automatic selected-account refresh with last-success/next-eligible status without repeated Sync; perform Sync→Manage without submission; switch timeframes with indicators and verify failure recovery; verify unavailable evidence has no grade/market conclusion; inspect narrow-screen badge layout. Record owner PASS/FAIL individually. Keep all untested original acceptance rows OPEN.

Final isolated iPhone Debug build: PASS. Initial isolated build exposed a dependency on an unrelated local directionEvidence property; candidate now fails closed without that dependency. Isolated focused Swift tests: 19 PASS. Canonical broader selection: 29 PASS. Both zero test failures; neither is physical acceptance.
