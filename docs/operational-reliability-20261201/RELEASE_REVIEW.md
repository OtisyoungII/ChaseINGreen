# Consolidated operational reliability candidate

Status: local staged synthetic qualification PASS; see SUMMARY.md and FINAL_RESULTS.json; NOT DEPLOYED / NOT INSTALLED. Production baseline is c51f06d9066bf1ceb129e1d334f080919c7f6c2c. No migration, execution gate change, authorization change, worker enrollment or infrastructure purchase belongs to this candidate.

## Integration boundaries

Backend is based on the independently qualified coordination/evidence lineage cc6a9a9 →3724912, itself descended from production. The five unchanged resource files match3036c762 exactly; the sixth (manual_context_cache) additionally supports short resource-specific display TTLs. No indiscriminate merge was performed. Other canonical backend edits remain untouched.

iOS is based on2b09e2c, adding selected-account provider refresh, exact Robinhood routing, truthful timestamps, chart array safety, durable intent status recovery and the accepted compiler correction. The APIService+BrokerSync integration contains only the new full-sync coalescing wrapper, excluding unrelated pending credential/session changes. Source snapshots and alternate indexes preserve canonical working branches, indexes and unrelated work.

Independent exports compile/test without unrelated canonical modifications. Test evidence hashes and full local log paths are recorded in test-evidence-manifest.json. Physical acceptance remains open.

## Runtime changes

- Existing two Aqua read slots gain a bounded fair wait (eight total / two per owner / two seconds). Trading reservations and transport limits remain unchanged; bounded two-second transport waiting avoids immediate chart/management rejection without charging provider admission before capacity is available.
- Persistence lock acquisition retries at most three times without replaying broker reads; exhausted contention is explicit, retryable and never represented as fresh data. The existing app refresh cooldown supplies bounded automatic recovery.
- Display-only symbols/candles/quote coalescing preserves original receipt times and exact owner/binding/fingerprint. Trading evidence remains independent.
- Closed-history reads occur before the short exclusive persistence lock. Concurrent checkpoint progress cannot be overwritten.
- Durable status differentiates an expired, unclaimed review from an attempted mutation. Unknown submissions are never resent; unrelated exact-target reductions remain independently eligible.
- Robinhood reads use exact persisted identity; disconnected connections invalidate eligibility without deleting account history. Kraken currency and source UTC offsets become visible without invented basis/P&L. Existing IBKR upload ingestion is unchanged.
- Resource containment releases invalidated cache scopes and obsolete Observer cursors; Kraken serialization avoids duplicate retained construction. No measured production RSS reduction is claimed.

## Remaining release and operational gates

Latest production application RSS448.71MiB and Render service memory464.35MiB remain above448MiB and its full retained growth is not yet attributed. The synthetic portfolio uses the real PostgreSQL18/auth/admission/ingestion paths but injected provider transport; it cannot establish live provider parity or broker execution. IBKR customer onboarding is currently owner-restricted; fixtures explicitly pre-enroll synthetic agents only to test existing-connection ingestion. This is not evidence of second-customer IBKR onboarding eligibility.

BUY/SELL and automated followers remain blocked by missing account-specific economics/rule evidence and incomplete operational copy dispatch qualification. No public API capability is labeled unsupported merely because Chase lacks qualified evidence. Existing private provider questions are not sent.

## Deployment/rollback preparation — requires separate approval

1. Recheck exact running revision, authorized branch, configuration, schema compatibility and rollback artifact. Review final candidate diff and evidence; abort on unrelated changes.
2. Deploy only a separately approved exact candidate with existing execution/automation gates unchanged. Do not enroll accounts or mutate data as part of rollout.
3. Verify health/auth/database, existing account/history counts, source timestamps, provider read behavior and memory. Monitor foreground management under background refresh.
4. Roll back code to the saved production revision if startup/auth fails, account identity leaks, history is overwritten, duplicate submissions occur, recovery remains unresolved, or sustained memory exceeds the accepted operating budget. Stop rollout on unexplained growth; do not use destructive cleanup to meet the threshold.
5. No schema change or backfill is introduced, so rollback is a code deployment only. Do not delete intents or truth events. Any attempted broker operation still requires independent read-only reconciliation; never replay a mutation after rollback.
6. In-place iPhone installation and the twelve physical checks require owner authorization. Preserve credentials, local data and all account grants. Broker operation acceptance is separately owner-confirmed.
