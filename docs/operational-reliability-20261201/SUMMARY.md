# Consolidated operational reliability qualification — December 1, 2026

**Local candidate PASS for staged synthetic reliability and Debug compilation; physical acceptance OPEN; production rollout NOT authorized.** No deployment, installation, broker mutation, grant change or automation activation occurred. Production remains c51f06d9066bf1ceb129e1d334f080919c7f6c2c.

## Final identical-source calibration

Isolated Linux512MiB/0.5CPU application and PostgreSQL18, real JWT/authentication, database/admission/ingestion paths; synthetic provider transport, no IP network. Two concurrent workload phases at each stage; real61-second budget intervals. No forced GC and bounded measurement serialization. These3–4-minute runs are short calibration, not sustained production capacity or250-user qualification.

| Traders | Seconds | Verified synthetic operations | Peak RSS MiB | Shutdown RSS MiB | Management p95/p99 ms | Peak pool occupancy |
|---|---:|---:|---:|---:|---:|---:|
| 1 | 191.2 | 2/2 | 246.54 | 246.54 | 225.1/234.9 | 5 |
| 2 | 256.3 | 4/4 | 253.60 | 249.55 | 428.5/470.2 | 8 |
| 5 | 218.8 | 10/10 | 282.08 | 278.16 | 1281.6/1392.5 | 15 |

All stages: zero unresolved mutations, blocked preparations, duplicate scoped trade identities, failed charts/editors and checked-out database connections at shutdown. Two-owner and five-owner stages each encountered one SYNC_PERSISTENCE_BUSY503 and recovered automatically after120.20/129.12seconds. No mutation was resubmitted. Database growth includes initial synthetic history imports (2.58/4.26/9.58MB), not steady-state daily growth. Expected401/403/409 security/lifecycle tests are retained.

Earlier failure evidence remains committed: five-owner14/15 management admission failure; subsequent10/10 transaction run with a chart503. Those are not passes. They led to bounded waiting at unchanged transport capacity. Earlier forced-GC/per-request serialization runs are not comparable memory/latency benchmarks. Full results, source hashes, per-stage counts, CPU, SQL timing and recovery records are in FINAL_RESULTS.json and compressed evidence.

## Confirmed causes and corrections

- Background503: PostgreSQL55P03 connection-row lock timeout, separately from handled admission-table contention. Provider history reads no longer hold the exclusive persistence lock; three bounded savepoint lock attempts preserve transaction atomicity. Exhaustion returns explicit retry metadata and uses the existing120-second foreground cooldown. No whole-transaction or broker-mutation retry.
- Shared read/transport rejection: bounded fair Aqua read waiting, one ordinary and one editor lane within four existing transport slots, and at mosttwo-second capacity waits. Admission is charged only once capacity is acquired. No provider limits or DB pool increases.
- Chart crash: actual Dec1 05:16:47EST Array._checkSubscript crash in CandleChartView.allVisiblePrices. Old indicator arrays were indexed using a new candle range. Immutable matching snapshots and bounded finite-value access fix the local path.
- Kraken: selected-account refresh previously only reread retained backend data. Exact-connection Sync restored; Purse/Business identities stay separate. Current Purse credentials are not declared broken without evidence. Unknown cost basis/P&L remain unavailable.
- Robinhood Crypto: registry omitted its verified connection binding, causing incorrect fallback routing. Exact owner/account/native/connection evidence is required; inactive connections invalidate eligibility. Existing Crypto Sync/holding access is restored, not new equity support.
- Aqua: selected visible foreground account refresh, shared full-sync work, short display-only cache coalescing and original timestamps. Execution evidence never reuses display-only cache.
- Reconciliation: read-only durable intent status distinguishes expired unsubmitted review from unknown mutation. Unknown submissions remain durable and are never blindly resent. Independent exact-target reductions do not inherit unrelated entry-economics requirements.
- Resource safeguards: Observer cursor cleanup, binding-cache invalidation and Kraken serialization repair preserved. No measured production RSS savings claimed.

## Verification and limitations

Canonical Debug and independent exported-candidate iPhone15Pro Debug builds passed with zero compiler errors (existing AppIntents metadata warning). Canonical Swift500tests and isolated456tests passed, each with one skip. Backend suites:163PostgreSQL/transport,188entry/protection/sizing/copy,140provider,83routing/lifecycle; overlapping suites must not be summed. Final transport change:5focused tests plus all final1/2/5full-PG stages. Existing delayed-fill and forced-restart evidence is preserved in the parent coordination candidate; no live broker execution is inferred.

Latest read-only production telemetry: application448.71MiB at06:53EST; service464.35MiB at06:54, window peak469.47MiB. Zero sampled DB checkouts/backlog; IBKR uploads200. Production remains above448MiB, and exclusive per-provider/native retained-memory attribution is unresolved. Local synthetic RSS includes fixture and instrumentation objects; it is not a production saving or sustainable capacity claim. Synthetic IBKR customer onboarding required explicit fixture pre-enrollment because current owner eligibility restrictions remain in place.

## Remaining work and release decision

A consolidated in-place physical-test candidate is prepared; use PHYSICAL_ACCEPTANCE.md after separate approval. Repaired-device acceptance remains OPEN for Aqua freshness, Kraken Purse/isolation, Robinhood holdings, IBKR timestamp continuity, indicator/timeframe/rotation, Journal/Calendar and management navigation. Existing earlier physical passes are preserved but do not prove this candidate.

Manual BUY/SELL/scaling/pending submission remains blocked by absent account-bound economics/risk evidence: applicable effective margin, fees/swap/conversion, program/reset/drawdown floors and protection-distance/freeze terms. Provider-native BUY/SELL and pending support is not labeled unsupported; Chase policy is distinguished from provider capability. Closures/cancel do not require entry economics. Existing private provider questions remain unsent. Complete Copy Trader dispatch, pending-fill/protection-failure recovery and live operational acceptance remain unfinished; automation stays OFF.

Do not declare broad production or five-trader sustained-capacity GO. Preserve unrelated work, credentials, authorizations, history, execution restrictions and Razer boundaries. No schema changes; rollback preparation is in RELEASE_REVIEW.md. Production deployment and installation require separately authorized exact commits.
