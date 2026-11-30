# Account lifecycle and request coordination integration — 2026-11-30

## Scope and provenance
One integration owner reconciled overlapping work without resetting, stashing or replacing either checkout. Pre-edit copies/hashes: `/tmp/chase-consolidation-20261130/`, plus `/tmp/chase-lifecycle-preedit-20261130.json`. Primitive connection/revision fingerprinting in ManualPositionManagement preserves the other session's Swift-package compilation correction. Unrelated application, intelligence and research changes remain unstaged. No trades, grants, enrollment, deployment or installation were performed.

## Current production evidence (read-only)
Production remains 4705222c356396d62437071dc0eb7e5a36cb851d. Owner-triggered sync receipts on November 30:

| Account | Receipt UTC | Open positions | Balance | Equity | Free funds | Margin |
|---|---|---:|---:|---:|---:|---:|
|317960|11:34:10.305606|4|9992.71|9993.42|4930.35|5063.07|
|317961|11:34:23.819779|4|10000.00|9995.73|4929.55|5066.18|
|317962|11:34:34.084280|3|10000.00|9978.76|5499.64|4479.12|

These are timestamped retained authenticated responses, not current executable prices. Pending-order lists were confirmed empty. Latest bounded seven-day closed-history counts: 22/0/0; these are not lifetime totals. Canonical ledger has 24 closed records for 317960, four dated today totaling +16.30, and 4/4/3 current positions across these accounts. Today's four closed rows have exact broker IDs and broker_confirmed provenance: W9340618295260303 (+12.40), W9340618295260302 (+12.45), W9340618295268882 (-4.13), W9340618295268881 (-4.42), each recorded quantity 0.05. No partial closure is inferred from a smaller new position. Reported partials remain unreconciled without matching broker events. Existing Journal/Calendar ledger inputs are populated; new physical display acceptance remains open.

317962 disconnect at 10:44:51.837792Z matches the owner's removal. Rebinding at 10:57:50.859Z preserved canonical UUID 4613b7fe-3643-585a-be33-b6cf11e4d2ab. Its previous grant is absent; no automatic restoration. 317960/61 grants preserved. Non-API accounts 317963/64/65 are excluded from this integration's execution/verification scope.

## Repairs
- Disconnect revokes exact binding authorization and increments lifecycle generation; verified reconnect retains stable account identity but not old permission.
- Current registry and holdings apply owner/connection/account lifecycle checks. IBKR participation=available remains eligible; historical storage is not deleted.
- Existing ledger invalidation reaches account roster, Calendar and room consumers. Copy selections/reviews are cleared on lifecycle generation, owner, foreground or roster change; saved drafts require matching connection+revision.
- Background rolling budget is four of the existing twenty requests, leaving sixteen for a six-read review, six-read confirmation and four-read reconciliation. Hard provider/account limits and cooldowns remain unchanged. Explicit owner sync/intake use interactive admission, not the passive allowance.
- Same synchronous management request reuses its exact-account core snapshot when adding instrument evidence; confirmation and reconciliation still fetch independently.
- Copy read verification uses one bounded context+instrument request with duplicate-read coalescing instead of separate passive context/catalog requests. It creates no trade intent or authorization. Existing display cache remains 16 entries/4 MiB/10 seconds; no new worker or persistent cache.
- Existing account controls use adaptive grid; positions beyond three expand within existing room. No replacement workspace.

## Verification
248 backend tests passed, one optional PostgreSQL-contract test skipped, 19 existing deprecation warnings. Separate isolated PostgreSQL 18 run: 90 passed, shutdown verified. Swift focused tests: 54 passed. Canonical connected iPhone Debug build succeeded; AppIntents metadata warning only. Logs: /tmp/chase-consolidation-backend-final2.log, /tmp/chase-consolidation-postgres.log, /tmp/chase-consolidation-swift-final2.log, /tmp/chase-consolidation-debug-final2.log. Tests do not establish live broker execution or physical acceptance.

## Resource and concurrency limits
Production sampled RSS from 10:34–11:34Z: approximately 360.5–387.3 MiB, one instance, below 448 MiB; this is sampled baseline evidence, not candidate workload qualification. New reads persist no additional observation history. Lifecycle adds bounded scalar fields to existing binding JSON, no schema migration. Manual stages are not one atomic budget reservation: simultaneous owner Sync/verification/authorization requests still share the same hard twenty-request limit and can return an explicit retry. Do not claim interactive contention is fully eliminated. Representative resource benchmarking remains a release check. Eleven isolated PostgreSQL admission/concurrency tests passed after correcting direct intake to use interactive admission; shutdown verified.

## Still unfinished / external evidence
Manual entry requires account-scoped verified cost/financing terms, effective margin including pending/hedged treatment, fresh program daily/total floors and protection distance/freeze specifications. Observed 1:2 unhedged margin advances evidence but is not proof of every margin rule; API leverage=0 is not zero required margin. Missing-cost fields are not zero. Provider request remains private and unsent. Risk-reducing exact-ID closures/cancellation do not depend on new-entry economics.

Copy event dispatch, pending-fill identity mapping, monotonic partial-fill consumption and owner-approved protection-failure recovery are internal unfinished work, not provider-only blockers. Existing manually opened positions remain excluded and unmapped. Copy and Auto Trader remain OFF. No claim of operational copied execution.

Observer/ML capture of the reported session is not established by account sync or closed-trade import. No research enrollment, new data copy, PostgreSQL research fallback or replacement Razer archive was introduced.

## Release and physical acceptance sequence
Prepare exact backend/iOS commits, review ancestry versus current production and verify memory/schema/rollback before separately authorized deployment and in-place installation. Backend first supplies lifecycle revision and optional verify_symbol context evidence; old clients remain compatible. Rollback must preserve revoked grants and durable intent history; old code may lack lifecycle invalidation, so do not reactivate copying during rollback.

Physical checks: refresh eligible roster without reconnecting; verify 317960/61 permissions unchanged and 317962 requires owner authorization only if desired; verify copy selection clears on a controlled lifecycle change without affecting historical records; run read-only verification once; inspect 4/4/3 position identities and 317960 closed trades across Journal/Calendar; verify visible compact controls and return navigation. Do not disconnect a live account just to test without owner approval. No live transaction is authorized by these tests.

## Final isolated-candidate checks
Clean index exports (excluding unrelated edits): backend 248 passed/1 optional skip; Swift 54 passed; iPhone Debug build succeeded. Additional intake regressions: 83 passed. PostgreSQL admission: 11 passed, shutdown verified. The first admission run exposed direct intake still using passive priority; corrected before commit. All unrelated pre-edit file hashes matched. No installed-build or production behavior claim follows from these local checks.
