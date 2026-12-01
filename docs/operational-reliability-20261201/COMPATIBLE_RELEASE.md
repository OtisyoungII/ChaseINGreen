# Compatible reliability release — December 1, 2026

**Decision: NO-GO for production deployment or physical acceptance.** Compatibility is repaired locally. Sustained concurrent Sync recovery and cold Pre-Trade evidence acquisition are still demonstrated failures. No deployment approval is requested on the strength of these tests.

## Exact ancestry and preservation

Backend input 105a08bef7c07423ccbc34dae80ce43bf06a5a0e directly inherits 8b37c0b76e57de4499333a60473b963339b96b89. iOS input d73ddecdc2f8f602893674093ee62a1a44bf43ab directly inherits 8b5bd5f39fb062e9f93061c29c39a23bd2e54a20. Neither input deletes baseline files. Complete baseline trees, including request reservations/reconciliation, retained position evidence, Robinhood exact binding, Kraken isolation and indicator safety, remain inherited. See compatible-ancestry.json for the exact input file deltas.

Follow-up source is prepared on repair/compatible-reliability-20261201 in each repository, descended directly from those inputs. No merge, reset, checkout switch or rewrite. Current canonical iOS HEAD remains 2b09e2c; backend working checkout HEAD remains ac92ee4. Unrelated uncommitted work is not included in the isolated source exports. Signed Debug artifact is 1.1 (15), com.APLDEVO.ChaseINGreen, and is NOT installed; see compatible-artifact.json for hashes.

Read-only Render lookup still reports production c51f06d9066bf1ceb129e1d334f080919c7f6c2c, deployment dep-dc6n03h5efls739ckltg, live since November 30. Do not deploy 8b37c0b alone or the nullable-only 105a08b directly to legacy clients.

## Explicit response compatibility

The nine known historical client source revisions in compatible-client-contracts.json all decode entry_grade as Int. d73ddec accepts Int? but does not yet advertise that capability. Marketing version 1.1 (15) has been reused and is not a sufficient wire-version selector. No authoritative fleet-installation inventory is available; defaulting every unmarked/unknown client to the legacy contract covers that uncertainty.

New clients send X-CIG-Market-Evidence: 2 only for /pre-trade/context and /trade-opportunities/analyze. This header cannot grant entitlement or execution authority.

| Evidence / client | /pre-trade/context | Embedded trade-opportunity context |
|---|---|---|
| Available, any client | Existing integer grade | Existing compatible object |
| Unavailable, absent/1/unknown header | HTTP 503 MARKET_EVIDENCE_UNAVAILABLE, no fabricated numeric grade, retryable=false | Optional pre_trade_context=null; opportunity envelope retained |
| Unavailable, header 2 | HTTP 200 with entry_grade=null, market_evidence_available=false, no unsupported assessment | Same explicit nullable object |

HTTP 503 is deliberate legacy error handling, not a broker outage classification. Known clients validate HTTP status before decoding. They cannot be made to display the new unavailable layout without an app update, but receive no null-grade successful payload or fabricated score. There is no automatic backend retry. New clients can roll back to the old backend: the unknown header is ignored, integer grades decode, and unavailable evidence is still suppressed locally. Legacy Gold responses lack evidence metadata; the new client conservatively withholds the grade during backend rollback.

Gold responses receive market_evidence_available without internal market_semantics/advanced levels. This corrects a dependency in the prior candidate that otherwise hid even supported Gold grades. Embedded contexts now use the same existing customer projection. Free remains 403 with either header.

Tests cover actual legacy Swift decoder source (8b5bd5f, renamed test types only), nullable decoding, Gold public evidence, unknown headers, and Free authorization boundaries. Nine historical APIService variants were checked for non-success validation before decode. The old-to-new and new-to-old success contracts are additive; no database migration is involved.

## Concurrent requests and known failures

The passive-accounting correction remains intact: completed tagged manual calls do not consume the passive quota; all calls still consume the overall account/endpoint limit. Outstanding transaction reservations, manual waiters and provider cooldowns remain binding. Legacy untagged rows remain conservatively charged until expiration. No provider rate limit, database pool or service allocation was increased.

Actual ASGI authentication, PostgreSQL 18 persistence/admission, synthetic IBKR/Aqua/Kraken/Robinhood transport and injected management acknowledgments/readback run inside Linux containers with no IP network, 0.5 CPU and 512 MiB application memory. Workload adds duplicated selected-account XAUUSD charts, 15m→1h switching, quotes and Pre-Trade enrichment to synchronization and exact-position management. Synthetic credentials only. No live broker request.

Initial one-/two-trader runs FAIL immediate chart availability: manual reservations deny passive calls and overlapping Sync can receive LOCAL_ACCOUNT_BUDGET. These failures are retained. Subsequent bounded recovery runs verify all 3/3 and 6/6 scheduled management operations, no unresolved mutations at completion, exact account isolation, no duplicate scoped history, reconnect identity preservation and no restoration of revoked grants. One/two deferred Syncs and one/two chart streams recover after cooldown. That is a recovery PASS, not uninterrupted availability.

The installed iOS candidate previously stopped after showing the failure. The follow-up schedules only one foreground recovery per failed chart streak, honors numeric or HTTP-date Retry-After (at least the existing 60-second local cooldown), cancels on background/navigation, and does not repeatedly retry after another failure. Selected timeframe and request-generation fencing remain. Existing account Sync 120-second failure cooldown is modeled without shortening provider waits.

**Sustained failure:** six-phase one-trader schedule, seed229, fails after four verified operations because Sync reaches a third unsuccessful bounded attempt under repeated management. The two-attempt guard is NOT removed. The scenario did not finish and is not accepted. Current admission prioritizes accepted management correctly, but separate full Sync still repeats evidence acquisition and cannot recover reliably under continued activity. Required next correction: reuse/coalesce eligible fresh account evidence and coordinate full Sync with the accepted transaction lifecycle without consuming its reserved reads, reusing authorization, resubmitting mutations or indefinitely starving account observations. Do not simply add retries.

**Cold analysis failure:** test_pretrade_passive_capacity_gap.py reproduces the actual PostgreSQL budget. _official_context_market reads symbols/quotes and then H4,H1,M30,M15… directly, outside the display coalescing path. Four passive reads cannot supply all required H4/H1/M15 evidence; it blocks at M30. Even skipping optional M30 requires five cold reads. The new contract truthfully returns unavailable, but AI levels/assessments are not operationally qualified. Required next correction: coordinate required closed-candle evidence across the existing bounded account-scoped cache/budget windows, retain original provenance/finality, and avoid duplicating chart/quote reads. Do not lower confirmation requirements, pretend retained quotes are executable, or raise provider limits.

Workload denial categories are internal MANUAL_CAPACITY_RESERVED and LOCAL_ACCOUNT_BUDGET. Separate injected upstream tests verify PROVIDER_HTTP_429 then PROVIDER_COOLDOWN and exactly one upstream call. This does not retroactively identify the December 1 historical 429 origin, whose production logs omitted the category.

## Resources and test results

See compatible-results.json for latency, pool, source-result hashes, stage memory and complete failure traces.

| Run | Peak RSS MiB | Final sampled RSS MiB | Verified synthetic operations | Result |
|---|---:|---:|---:|---|
| Initial one trader | 247.91 | 247.91 | 3 | FAIL chart availability |
| Initial two traders | 260.57 | 260.57 | 6 | FAIL chart availability |
| One with bounded recovery | 252.83 | 252.83 | 3/3 | Recovery PASS only |
| Two with bounded recovery | 258.81 | 252.54 | 6/6 | Recovery PASS only |
| Sustained one, six planned phases | 252.80 | 252.80 | 4; run aborted | FAIL Sync recovery bound |

Recovery manual-request p95/p99: one 216.02/216.02ms; two 495.86/496.99ms. These include the small synthetic management request sample and are not a production latency guarantee. Pool checked-out peaks 7/12 in the recovery runs use unchanged SQLAlchemy defaults (pool_size5/max_overflow10). No pool expansion or starvation exception was observed. Three-phase runs retain no unresolved mutation; sustained run is incomplete and cannot establish success for the two unfinished operations.

Local warmup grows RSS from ~208 MiB, then plateaus around 249–253 MiB during late sustained samples. SQL compilation cache settles around145 entries; passive display payloads remain about9 KiB, not an explanation of the entire RSS. No production memory saving is inferred from these non-comparable runs. Synthetic paths exclude live TLS/provider behavior and cannot reproduce the production process lifetime. No full production heap profiling was enabled.

Read-only production evidence: service metric peaks470.08 MiB during07:00–08:25 ET and ends442.64 MiB; separate process RSS stays454.62–454.66 MiB during08:15–08:24. Do not compare these as identical accounting. Same instance/PID remains. Recent RSS is flat but ABOVE448. Counts stable:12threads,6tasks,0checked-outDB,0syncbacklog,0Krakenwebsocket workers; Yahoo6candle entries/999rows and Kraken6OHLC entries/1200rows. These low-overhead counters do not attribute all retained/native allocations. Production lifetime growth remains unresolved; no restart was used as an optimization.

Qualification: 460 Swift tests, one skipped, zero failures; signed physical-device Debug build succeeds; 178 focused backend regression tests pass;29 final wire/entitlement tests pass;107 PostgreSQL management/admission/restart tests pass;1 PostgreSQL test confirms the cold-analysis gap (a documented defect, NOT feature acceptance). Initial obsolete test mocks and an isolated test import failed, were corrected to use real response schemas/imports, and reruns passed. No test failure is hidden by treating nullable evidence as a fabricated grade.

## Exact rollout sequence — staged only, blocked pending repairs and approval

1. Resolve the two reproduced coordination/evidence blockers and repeat the same failed seeds, sustained workload and one-/two-trader suites. Establish resource trend over the representative run, not just a cold startup. Preserve all negative evidence. Obtain separate approval of the resulting exact backend and iOS SHAs; current branch is NOT deployment-qualified.
2. Read-only preflight: capture live deployment SHA/rollback artifact, service configuration fingerprints without secrets, unchanged execution/automation gates, schema compatibility, account/binding/lifecycle/grant identities and history invariants. Compare dynamic history by exact IDs; the owner may continue trading externally, so frozen counts are not the invariant. No migrations, enrollment or credential/grant changes.
3. Before code rollout, inspect existing durable intent states. Never delete or reset pending/submitting/MUTATION_UNKNOWN intents. Avoid deployment while an owner-confirmed submission is in flight; complete independent read-only reconciliation first. No blanket resubmission. Ordinary quote/Sync work is read-only at the broker.
4. Deploy only the separately approved compatible backend SHA to the existing service, preserving environment/gates/resources. Backend FIRST is safe for old clients through the explicit legacy contract. Verify exact SHA, health/DB/authentication, both contracts and account-scoped read behavior. Monitor448MiB operating target and p95/p99/error/reconciliation trends before advancing.
5. Install the exact signed Debug artifact in place on Otis's iPhone15Pro, preserving bundle ID/data/login/keychain. No uninstall/reset. Confirm installed provenance by artifact hashes/receipt, not version1.1(15) alone. Do not install this prepared artifact without approval.
6. Run existing read-only physical acceptance one check at a time: automatic selected-account freshness; Sync status/last observation/next eligibility; XAUUSD chart/label; indicator timeframe changes; evidence-qualified assessments and Gold visibility; Sync→Manage without confirmation; account switching; Journal/Calendar integrity; background recovery and memory. Owner PASS/FAIL required. No trade or copying activation.

Rollback triggers: incorrect identity/grant behavior, lost history, duplicate broker submission, falsely verified result, nonrecovering accepted transaction, sustained operating RSS above448MiB, memory approaching allocation, or substantial confirmed regression in health/latency. Before rollout set explicit observation windows and compare the measured baseline. Do not use rollback as a memory optimization claim.

Rollback target is the exact live c51f06d artifact, after verifying it is still available at execution time. No schema rollback or database restoration is required for these source changes. Stop advancing the rollout; preserve durable intents and correlate each ambiguous operation to exact account/order/execution/position IDs. Prefer finishing read-only reconciliation on the new coordinator before reverting. A forced rollback during an unknown outcome does NOT prove the older coordinator can finish it; retain MUTATION_UNKNOWN and use the existing scoped read-only recovery path without sending a mutation again. Test that mixed-revision recovery explicitly before GO. The new intent-status endpoint is absent on c51, so an app rollback may also be needed for that screen; never translate a404 into successful execution. Preserve account grants and Copy/Auto OFF.

Physical acceptance remains FAILED/OPEN. No install, deployment, broker mutation, production authorization change or automation activation occurred during this preparation.
