# Local qualification — manual execution, scaling and Copy Trader

2026-11-29, MacBook. No deployment, activation, enrollment, installation or broker mutation.

## Baselines and integration

Backend `6b81e0fdba40d3a442f49fd076dc39bd8be2f3ec` already descends from official Aqua read routing `e2b36fbac314d44e3cb046f7c925143f677aa354` and resource containment `f35a3cd399598ced93c67a72560d0cf900c6a738`. No merge or candidate replacement was necessary. iOS `388d06eb153b4ea356404e6cc99d6a66b31f3a5a` descends from navigation/Replay/rotation `1ab0bdc` and Aqua context `6653744`. Existing admission leases, explicit enrollment, read-only defaults and Razer-independent customer operation remain unchanged.

## Confirmed PostgreSQL defect and correction

Initial isolated PostgreSQL 18.6 run: 32 passed, 16 failed. PostgreSQL returned the same timestamptz expiry with a non-UTC offset, changing its JSON representation and therefore the frozen proposal hash. This safely blocked confirmation but made valid persisted actions unusable. The shared hash now canonicalizes aware expiry instants to UTC. It does not change the instant, proposal content or authorization checks. Existing hashes created from UTC remain compatible.

Broad local regression run: **598 passed**. Focused scaling/copy run: **39 passed**.

Final isolated PostgreSQL run: **53 passed**, including two different competing intents, concurrent duplicate confirmations, abrupt process termination after durable admission but before response, actual PostgreSQL restart, no retry after restart, and UTC/Detroit/Tokyo frozen-hash round trips. Copy qualification reuses the existing intent ledger and unique client key: concurrent identical copy events produce one non-executable preview claim, no submission. Existing claims are never automatically retried.

Runner: `tools/qualification/run_manual_postgres.py`. A unique 0700 temporary PG18 cluster, Unix socket only, no TCP, fixed disposable database name and marker checks; no production URL. Logs/data retained in `/tmp/cig-manual-pg-kxho8qgl`. Shutdown verified with pg_ctl status after fast shutdown. No production migration or cleanup.

## Scaling and account protection

`manual_account_risk.py` extends the existing `EvaluationRiskEvidence` / `qualify_risk` primitives. Existing official manual ticket previews invoke it server-side. The request schema accepts no client risk proof, limits, leverage or permission grants.

The assessment requires server-retained provider-qualified economics bound to owner/account/connection, credential fingerprint, exact current snapshot hash and fresh timestamps. It combines existing marked-to-stop exposure, all pending commitments and the proposed increment; it never assumes hedges cancel risk. Spread is already included in executable entry-to-stop geometry. Commissions, overnight reserve and execution uncertainty are explicit per-lot inputs. Missing SL or economics blocks additions.

Margin uses the evidenced effective account leverage once, current official `freeFunds`, a required buffer, and conservative additional pending margin reservations. Static/trailing drawdown and daily/floating loss allowances reuse the existing exact-account evaluator. Trailing rules require complete authoritative floor/high-water evidence; incomplete program restrictions, per-instrument combined-volume limits, gross notional limits, stale or changed account truth fail closed.

The existing close/partial/cancel and protection engine remains separate: absent new-entry risk qualification does not itself block an otherwise authorized, technically safe risk reduction. Native trailing-stop execution remains unqualified and disabled. Stop widening remains rejected. Break-even means entry price, not guaranteed net-of-cost break-even. Stops and model reserves cannot guarantee losses through gaps.

**Not live-qualified:** there is no qualified production writer populating the new server-retained risk proof yet; current account-specific costs, effective leverage, margin and prop-rule evidence remain required. Entry/addition/pending amendment are PREVIEW_ONLY, always `can_submit=false`. Passing offline calculations cannot enable a sender. Full entry/amend dispatch, fill/protection readback and lifecycle acceptance remain required before execution activation.

## Copy recovery findings and local qualification

Searches of the integration tree, canonical backend, iOS source, all-ref commit messages and backend history for `Copy Trader` found the existing `copy_trade` permission vocabulary, shared intent/transport/management/reconciliation components, but no recoverable copier worker/master-follower router. This is bounded repository evidence, not proof that no external prototype ever existed.

`copy_qualification.py` is an offline planner feeding existing manual ticket and management previews, not a second execution engine or polling worker. Direct Copy requires no inference/Razer. Intelligent Copy pauses additions when inference is unavailable or has not approved the decision. Reductions/protection can proceed to existing validation independently of inference and pause-new-entry status. Exact follower mapping, account identity, explicit size, stale events, recursive copy sources, closed masters and repeated event keys are checked. Pending cancellation, reductions, closes, break-even and SL/TP use existing action semantics; entry/addition use the existing non-executable ticket.

The existing intent table stores a `copy_qualification` draft claim with zero executable quantity and no approval/admission. The existing unique client ID and account lock prevent duplicate preview processing. There is no live copy endpoint, enrollment writer, dispatch loop, master event subscription, automatic sizing, production inference integration or activation switch added. Durable live master/follower position mappings, broker-event ordering/close barriers and end-to-end follower reconciliation remain unqualified. Planning tests must not be represented as a working live copier.

Proposed owner configuration only: master 317960; followers 317961 and 317962. No canonical IDs or connections were inferred or enrolled. Every account must be independently verified as legally owned by the same customer, eligible and permitted for its current program.

Aqua's official [copy-trading policy](https://help.aquafunded.com/en/articles/11877755-is-copy-trading-allowed) permits copying between the account holder's own accounts; its [trade-copier policy](https://help.aquafunded.com/en/articles/11831659-are-eas-trade-copiers-allowed) still requires compliance with all trading rules. These general policies do not establish the three accounts' current phases, loss rules, API mutation privileges or authorization to activate Chase.

## iOS acceptance artifact and sequence

Canonical Debug build succeeded for Otis's iPhone 15 Pro `00008130-000158A20109001C`. Bundle `com.APLDEVO.ChaseINGreen`, **1.1 (15)**. Signature verification passed. One AppIntents metadata warning (no AppIntents framework); no compiler errors. Artifact:
`/Users/otisyoung/Library/Developer/Xcode/DerivedData/ChaseINGreen-gpjkpomcrldwtgafrtaigxeiecdp/Build/Products/Debug-iphoneos/ChaseINGreen.app`
Binary SHA256: `f9ce6518dd863de147e1044fd5b1f1cd4e8cfebb14bd30d0ccd1d7eb5b0c1099`.

Built from the canonical worktree including preserved pre-existing modifications, not falsely certified as a clean-checkout binary. All 64 pre-existing file hashes outside generated `.build` remained unchanged. No installation performed. 47 selected Swift tests executed: 46 passed, one optional retained-production-excerpt test skipped because no excerpt was supplied. Physical acceptance remains OPEN.

After installation authorization:
1. Reverify artifact signature/hash, target **Otis's iPhone 15 Pro**, and update this bundle in place; no uninstall/reset/logout.
2. Test Broker Room carousel, exact account selection and return preservation individually; then portrait/landscape and Universal Positions.
3. Admin → visible Decision Replay: Play/Pause/scrub/restart, background/return and account switching. Gold real-trade Playback remains unresolved and must not be substituted.
4. Selected Aqua account/instrument → **Add Exposure — review order ticket**: inspect account identity, sizing and preview-only/server protection status. Do not submit. Production endpoints may remain unavailable because these backend changes are not deployed.
5. Existing exposure → **Manage Protection** / **Reduce Exposure / Partial Close**: inspect explicit controls and disabled reasons. No live confirmation during this acceptance.
6. Broker Room destinations → **Copy Trader · qualification**: local master/follower selection, distinct modes, OFF status, disabled pause explanation, clear local proposal. No credentials, enrollment or mutation. Decision history explicitly unavailable, not fabricated.
7. Verify non-Admin isolation and repeated-navigation memory recovery. Record each physical result before proceeding to the next; no issue closes merely from a build/test.

No new production tables, workers, services, subscriptions, polling, credentials or research routes. Manual trading remains independent of ML, Observer, Razer and Auto Trader. All execution and copying remain inactive.
