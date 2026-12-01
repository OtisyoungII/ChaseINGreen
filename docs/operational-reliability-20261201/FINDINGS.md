# Operational reliability findings — December 1, 2026

Production remains c51f06d9066bf1ceb129e1d334f080919c7f6c2c. No deployment, device installation, grant change, provider mutation or automation activation was performed. The connected iPhone reports 1.1 (15); its bundle metadata does not independently prove a Git SHA. Canonical iOS HEAD remains 2b09e2c1aefd793718d364e17af03da105b3883a. Source changes are local candidates, not physical acceptance.

## November 30 partial-close incident

Intent 8784b9a0-9647-4b78-9ba5-d5c0bf3c0879 belongs to account 317960 / canonical de2e3420-a3c2-5253-aa05-51b3eaf4a94a / connection b79f2a4d-34dc-5475-a32a-6f4eee5d07c4. Its target is W9340618295287010. The frozen reduction is 0.01; the recorded pre-action position quantity is 0.05. Preview succeeded at 2026-12-01 03:46:49 UTC (November 30 22:46:49 EST); confirmation returned HTTP 409 at 03:46:52 UTC.

The durable state remains `previewed`. Owner approval, admission consumption, submission attempt, broker order ID and reconciliation timestamps are NULL. Thus there is no recorded submission claim or broker acknowledgment for this intent. This is not evidence of a completed close awaiting readback. The exact historical 409 response body was not retained, so its underlying rejection reason is unproven.

The app marked an intent unresolved before sending confirmation and retained that warning on every error. The repair adds an owner/account/connection-scoped, read-only durable-status endpoint. An unclaimed preview can release the local warning only after its confirmation deadline expires; an in-flight or claimed action remains protected. Refresh cannot clear ambiguous state merely because it is absent from the context list. No intent is deleted, resent or forcibly resolved. Independent exact-target reductions/cancellations may proceed around a different unresolved management target; unknown entry identity and same-target operations remain blocked.

The latest inspected retained row for this position was confirmed at 2026-12-01 09:00:38.991066 UTC with quantity 0.05. It is a timestamped retained snapshot, not a claim about the owner's current live exposure. No authenticated provider read was initiated from this inspection.

## Broker freshness and identity

- **Kraken Purse:** connection 6008e8f0-66a1-4a2a-b4d3-177235afbd53 last synced December 1 01:48:52 UTC, matching the reported November 30 20:48:52 EST. Its saved status is synced, but that does not establish current authentication or an active refresh worker. Broker Room only reread retained records and offered provider Sync for Aqua. The repair supplies exact-connection Kraken Sync. No credential failure has been established and no reconnection is requested.
- **Kraken Business:** separate connection 5b445752-93b6-4cde-b35a-62df1c98da28 last synced 09:13:10 UTC. Saved BTC price and position receipt exist; cost basis is zero/unknown and P/L NULL. The portfolio omitted currency even though the verified Kraken account snapshot supplies USD. The repair exposes that denomination, never substitutes market price for cost basis, and preserves missing P/L. Business canonical account 60e62dcb-73e5-4a45-93bb-00adb69f4d11 and Purse 19df0b0c-e664-48ed-9fac-990944bacef7 remain distinct. Similar dust quantities are not proof of cross-account contamination.
- **Robinhood:** latest recorded refresh at 09:11:10 UTC succeeded: one account, holding and order; 92 products over five pages; one quote. About 8.1 seconds was spent in bounded provider reads/pacing; normalization and persistence were milliseconds. Its registry omitted the persisted connection binding, causing the UI to skip the Robinhood truth path and display the generic IBKR fallback text. The repair recovers only an exact, unambiguous owner/canonical/native/connection match, adds existing Crypto refresh access and removes incorrect IBKR language. Equity/options support is not implied.
- **IBKR:** Business uploader evidence reached 09:45:01 UTC; Personal was disconnected with its last sync at 05:12 UTC. No Windows Gateway/uploader was investigated or changed. The iOS control retrieves uploaded evidence and explicitly does not initiate Gateway synchronization.
- **Observation timestamps:** legacy UTC datetime columns were serialized without an offset. The iOS ISO8601 formatter rejected them. The backend now emits explicit UTC offsets for position observation and price timestamps. Source receipt time is not replaced with fetch time.

The existing Broker Room task now scopes refresh to the visible selected account and active scene. There is one loop, shared cooldown admission, cancellation/late-response fencing, and no permanent per-user worker. The initial automatic provider cadence is conservatively 90 seconds, with a 60-second explicit refresh cooldown and 120-second failure cooldown. This is NOT a streaming/scalping freshness claim. History remains bounded by its existing five-minute checkpoint. Further cadence changes require measured provider-budget qualification, not larger limits. Duplicate full Aqua Sync requests share one bounded owner/account/parameter task; logout cancels/fences them.

## Analyze and charts

Official symbols were repeatedly read for catalog, quote and candles. The repair reuses the existing bounded display cache (16 entries / 4 MiB encoded limit / 512 KiB per entry), with original timestamps, 10-second catalog/candle reuse and at most 2-second quote reuse. Every access revalidates the owned binding; credential fingerprints partition entries. Execution compilation and confirmation do not consume these display snapshots.

CandleChartView indexed an earlier indicator snapshot using a replacement candle range. Its initial empty snapshot and larger timeframe replacement could exceed array bounds. Indicators are now calculated from the same candle input as the chart, and visible-series reads reject out-of-range/nonfinite values. Same-length replacement also recalculates. RSI/MACD/Bollinger choices are preserved. Three focused history-replacement tests passed. The owner reproduced the installed-build crash on December 1 at 05:16:47 EST. The new IPS reports EXC_BREAKPOINT/SIGTRAP on thread 0 through Array._checkSubscript and closure #7 in CandleChartView.allVisiblePrices. This confirms the array bounds defect rather than an OOM termination. The sanitized stack and raw-report SHA-256 are retained; the original report is preserved privately on the MacBook. Repaired-build physical, rotation and background acceptance remain OPEN.

## Execution and copying boundaries

All three intended Aqua bindings retain manual authorization records (317960 revision 2; 317961/317962 revision 1), verified credentials and no revocation at inspection. No authorization was issued or changed. These facts do not establish present operation eligibility by themselves.

All three lack `manual_economics_profile` and snapshot-bound `manual_account_risk` in production. Existing authoritative economics producer therefore cannot establish account-specific entry risk. Missing items remain effective margin applicability, fee/swap/conversion terms, exact program/reset/floor evidence and protection-distance/freeze terms. Existing owner-reported 1:2 leverage advances evidence but is not silently converted into a complete, current account risk profile. The existing private provider request remains unsent; do not repeat token validation or invent zero restrictions.

The stop requirement for new exposure, snapshot risk proof and runtime qualification gates are Chase policies/implementation controls, not claims that the provider lacks BUY/SELL or native pending-order support. Exact-position closures/cancellation do not require entry margin or stop-distance inputs. Their actual broker-confirmed acceptance remains separate from injected synthetic results.

Existing Copy Trader mapping/recovery, owner/connection isolation and shared engine are preserved. No historical position adoption, follower reauthorization, enrollment or activation occurs. Entry economics, complete operational dispatch/protection-failure recovery and owner-controlled live acceptance remain unfinished; a preview is not a successful trade.

## Memory and containment

Read-only Render metrics at 10:00 UTC show 470.07 MiB service usage; observed maximum in the sampled window was 471.07 MiB. Existing application diagnostics at 09:56–09:59 UTC report 454.15 MiB process RSS, 12 threads, six asyncio tasks, zero checked-out DB connections, zero sync backlog and zero Kraken workers. Named caches were stable (999 Yahoo candles, 1054 shadow rows, six HTTP cache entries). Both measures exceed the 448 MiB operating ceiling, but service usage and process RSS are not interchangeable.

No full heap snapshot, extra production process, restart or configuration change was used. Named counters do not explain the retained growth; native/allocator retention versus uninstrumented Python objects remains unresolved. Resource candidate 3036c762 is separately preserved and tested for Observer cursor cleanup, lifecycle cache invalidation and Kraken serialization. Prior comparable measurements did not show an RSS reduction; no such claim is made here. Razer research boundaries remain intact.

## Qualification progression

Initial one-owner run: 3/3 synthetic mutations independently verified, 16/16 Sync HTTP 200, no unresolved operations, peak/retained RSS 245.45 MiB, management p95/p99 237.8/268.2 ms, idle DB checkouts zero.

Initial two-owner run: 6/6 verified, no unresolved operations, peak RSS 250.59 MiB / retained 246.52 MiB, management p95/p99 501.6/545.6 ms, pool occupancy peak 9. However four of 32 Sync calls and one chart were rejected by the internal two-slot Aqua read gate. This is a lower-stage failure, not provider throttling; no escalation to five users occurred.

A bounded FIFO wait now precedes those same two worker slots: at most eight waiters, at most two per owner, two-second deadline, no DB connection held while waiting, cancellation removes only its waiter. Provider limits, execution reservations and worker counts are unchanged. Requalification results and exact source hashes accompany the release review. A cgroup sample lower than sampled RSS in the two-owner run is an inconsistent measurement and must not be used as a memory-capacity claim.


## Follow-up: exact synchronization 503 and bounded recovery

The post-FIFO two-owner run recorded request 95b55b5f2e9f4574a27fa2e0702d8270, HTTP503 after 525ms. Its generic route response concealed PostgreSQL SQLSTATE55P03: at 10:19:28.283 UTC, a 100ms lock timeout while locking broker_connections. This was persistence contention, not a provider rate-limit response. Admission-table NOWAIT contention in adjacent diagnostics is separately handled and is not that failing statement.

The correction retries only the connection-row lock before observation writes, using savepoints: maximum three 100ms lock waits with 25–75ms jitter between attempts. It never repeats a provider read, mutation or whole transaction. Permanent contention returns SYNC_PERSISTENCE_BUSY with Retry-After15; the existing selected-account loop retries after its120s failure cooldown, with no extra timer/worker and no force bypass. Authorization, binding fingerprint, newer-snapshot fencing and source timestamp checks still run before projection. Partial writes roll back on failure. Dedicated PostgreSQL tests cover transient and persistent contention.

The full canonical Swift suite passed500 tests (one skip); an isolated scoped-source export passed456 (one skip) and its iPhone Debug build succeeded. The difference is unrelated local tests/features deliberately excluded from the release. The canonical compiler correction is preserved. Neither build was installed.

At05:42EST production remains c51f06d. Existing logs show456.93MiB process RSS,12threads,6async tasks,zero checked-out database connections,zero sync backlog andzero Kraken workers. Render service memory at05:40EST is467.94MiB. These are different measures; both remain above448MiB. No heap dump, restart or production configuration change was made. Named counters still do not establish the source of all retained allocations.


## Follow-up: recovery proof and chart transport contention

A deterministic isolated PostgreSQL lock holder forced the projection timeout. The two-owner run also encountered one natural persistence deferral. Both exact accounts recovered on their next eligible scheduled refresh, after143.7s and131.4s respectively; two early refreshes were suppressed during cooldown. Six synthetic management operations independently reconciled; no unresolved mutations or pending synchronization recoveries remained. The raw503s remain in evidence. This tests existing foreground selected-account behavior; no claim of unattended iOS background refresh is made.

That run exposed one distinct chart503: symbols BUSY / MANUAL_TRANSPORT_CAPACITY_RESERVED. The ordinary transport lane previously waited only250ms. It now waits at most2s for its own existing lane; it cannot borrow the editor/transaction reserves, and provider admission is not charged while waiting. No slot count, request budget or database pool size changed. Read errors now retain failure_category/retry_after rather than collapsing distinct causes into generic unavailability.

The following two-owner run (seed563) completed32/32 Sync requests with no chart429/503,6/6 verified operations,zero unresolved mutations andzero editor failures. Peak/retained RSS254.95/247.37MiB; managementp95/p991114/1261ms; idle DB checkouts0. These are short-run observations, not long-term capacity/SLA proof. The five-owner stage follows this pass.

Manual entry/protection/sizing/copy regressions:188 passed. Final isolated PostgreSQL/transport qualification:163 passed with clean shutdown. Routing/lifecycle/cache suite:83 passed. Earlier provider regression suite:140 passed (50 existing warnings). These suites overlap; do not sum them as unique coverage. No live broker operation was performed.

Per-stage memory records are retained in provider-stage-memory.json. Shared allocator/cache warmup means RSS deltas are not uniquely attributable heap sizes. The first earlier IBKR sample also included prior legacy-history fixture allocation; the later harness explicitly separates that allocation. The process has synthetic provider dictionaries and bounded measurement buffers; its RSS cannot be equated to production. Production retained growth remains unresolved.

## Measurement integrity correction

Earlier portfolio runs forced Python garbage collection at every resource sample and wrote the complete expanding timing/response payload after each request. These actions perturb allocator retention and contention under the 0.5-CPU limit. Their transaction, isolation and fault-recovery evidence remains useful, but RSS and latency are not clean capacity measurements or proof of production memory savings. The harness now observes normal collection and throttles evidence serialization to once per ten seconds, with mandatory final/crash checkpoints. Identical final application source is being recalibrated sequentially for one, two and five owners. Short calibration cannot establish sustained production capacity.

The final pre-calibration five-owner run independently verified 15/15 simulated operations, no unresolved mutation and no blocked preparation. Six background503 responses resolved through five recovery chains; one required two deferrals and286.57seconds, others123–124seconds. No mutation was retried. The previous14/15 run is retained as a failure, not relabeled a pass. Its exhausted manual transport wait led to bounded2-second admission waiting with the same four slots and unchanged provider limits.

## Final chart contention correction and production follow-up

The lighter-instrumentation five-owner seed75 run failed chart availability: one candle read returned BUSY/MANUAL_TRANSPORT_BUSY while all four global transport slots were occupied. Ten of ten simulated transactions verified, and four background recovery chains completed, but this does not override the chart failure. Retained shutdown memory is not established for that aborted run. Ordinary reads now wait boundedly (two seconds) at the shared transport gate as well as their own gate. One ordinary and one editor permit still preserve two slots unavailable to passive traffic; no provider budget, concurrency count or database pool is increased. Five focused transport tests pass, including global contention and no duplicate read/token charging. All1/2/5 stages are being repeated with this exact application source.

Read-only production follow-up, December1 06:54EST: deployed c51f06d unchanged. Render service memory464.35MiB, window peak469.47MiB. Application diagnostic06:53EST reports448.71MiB,12threads,6tasks,zero checked-out DB connections andzero pending syncs; IBKR snapshot posts200. Kraken6OHLCentries/1200rows,3tickerentries,zero websocket/reconnect workers; Yahoo6candleentries/999rows,1054shadowrows. Memory declined without deployment or restart, so neither monotonic broker leakage nor production savings from this undeployed candidate are established. Shared/native/allocator attribution remains unresolved.
