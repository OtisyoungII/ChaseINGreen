# IBKR synchronization and Batcave accuracy — November 29, 2026

## Root cause and operational recovery

The Mac Gateway was authenticated/connected/established, but its existing launchd upload worker was stopped (no PID, prior exit zero). The previously committed supervisor repair was present, but recovery had not been started after reauthentication. PostgreSQL retained November 19 12:44:44.351957 UTC account observations; its last worker heartbeat was November 22. Login did not restart ingestion.

Verified the existing connection, expected account set, owner mapping, exact local/production sequence equality and available exclusive worker lock. Started ONLY the existing `com.chaseingreen.ibkr.personal` service through its existing service.py command. No enrollment, credential replacement, Gateway restart, provider switching, schema change or backend deployment.

Five consecutive complete uploads were observed at 07:08:52, 07:09:53, 07:10:53, 07:11:55 and 07:12:57 UTC on November 29 (2:08–2:12 AM ET), each containing both accounts. PostgreSQL independently confirmed current snapshots and normalized rows. Service remains running. The sequence and active worker identity are preserved.

## Independent account truth

Only one IBKR connection exists in production: existing Personal IBKR, UUID `65b1fdf8-49af-41a2-85fb-421c28dfbdc6`. It exposes two provider-reported INDIVIDUAL accounts. Both canonical-account owners match the connection owner. Do not relabel the second Individual account Business.

| Account | November 19 holdings | November 29 recovered holdings | Before → after net liquidation | Before → after cash / available funds |
|---|---|---|---|---|
| …1141 | SKM 13; CHTR 1.4 | IBKR 0.4; GAU 20 | $666.81 → $507.02 | $33.51 → $435.28 |
| …5747 | CHTR 1; XAIR 43 | SKM 0.9; GAU 50 | $219.71 → $195.87 | $4.67 → $70.81 |

Current provider-reported position economics:

| Account | Instrument | Quantity | Market price | Market value | Unrealized P/L |
|---|---|---:|---:|---:|---:|
| …1141 | IBKR | 0.4 | 78.5400009 | 31.42 | 0.51 |
| …1141 | GAU | 20 | 2.01601555 | 40.32 | 2.99 |
| …5747 | SKM | 0.9 | 26.95000075 | 24.26 | -0.85 |
| …5747 | GAU | 50 | 2.01601555 | 100.80 | 6.80 |

USD. These are broker-reported marks in newly collected account snapshots, NOT independently timestamped live market ticks. Account-level unrealized/realized P/L was not supplied and remains unavailable; it was not fabricated by summing or assuming a basis. Cash changes cannot be labeled trading returns.

The old CHTR quantities were 1.4 in …1141 and 1 in …5747, not evidence of a single account quantity conflict. Old absent rows are no longer open. Their history remains retained; exit price/P&L are unconfirmed. Recovery of current positions does not reconstruct activity throughout the outage.

There is no separately enrolled Business connection in the inspected production database and no second local Gateway/configuration on this Mac. Razer/second-session identity remains UNVERIFIED; the owner's second login location was requested. No connection or Business mapping was invented.

## Verified UI repairs

- Decode provider `asset_class`; present IBKR stocks/ETFs as holdings with cost basis, not invented trade entry or derivative protection.
- Decode existing `last_known_valuation.market_value` and `net_pnl`. Stale broker values can be displayed as explicitly last-known; missing values stay unavailable. Previously the backend deliberately removed current stale economics and the card did not decode the retained alternative.
- Show observation timestamp on the primary card and stale/unconfirmed warning; retain separate quote freshness evidence. Room source time prefers actual last successful observation over receipt time.
- Use a saved account alias when supplied; otherwise display IBKR account plus immutable account suffix/classification rather than the legal name. Universal and room cards share the same presentation.
- Require provider, canonical account and compatible connection identity. A contradictory canonical ID cannot fall through to a matching legacy field. Explicit native-ID fallback is allowed only without canonical identity.
- Failed account requests now propagate an error instead of silently returning cache as a successful new read. Retained rows remain available for honest offline presentation.

Refresh follows existing backend GETs, not a new provider polling loop. Room refresh/30-second foreground updates read account and position endpoints. Provider synchronization is performed by the independent existing local worker. Shared account cache expires after 15 seconds, forced refresh bypasses freshness, and session generation protects owner changes. Integration Rooms and Universal share the same positions array.

## Verification and release boundary

- 84 focused backend tests passed, including new same-stock/different-account quantities and valuation, owner isolation, and older-observation rejection. Four existing datetime deprecation warnings.
- 25 focused iOS tests passed, including five new accuracy/cache regressions.
- Exact staged canonical ChaseINGreen Debug build succeeded for generic iOS, without signing/install/upload. Existing unrelated dirty work excluded through the established staged-source export.
- Physical Batcave rendering is NOT newly verified; the new UI is not installed or in TestFlight. Build 1.1 (15) can read recovered production data, but these presentation changes await release authorization.
- Production `broker_accounts.display_name` is still absent. Alias persistence remains blocked by the pending migration. No migration bypass or deployment occurred.
- No trades, orders, broker-account mutations, execution changes or credential changes.

Logs: `/tmp/chase-ibkr-repair-tests-20261129.log`, `/tmp/chase-ibkr-ios-tests-20261129.log`, `/tmp/chase-ibkr-debug-build-20261129.log`. The worker's existing private log retains complete acknowledgment evidence. Keep it private; do not export credentials.
