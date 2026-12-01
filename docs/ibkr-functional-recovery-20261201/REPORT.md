# IBKR functional recovery and private Razer handoff — December 1, 2026

## Decision and provenance

LOCAL QUALIFICATION PASSED; PHYSICAL ACCEPTANCE OPEN. No deployment or installation is authorized by this assignment. IBKR is not declared repaired or owner-accepted.

Separate `repair/ibkr-functional-recovery-20261201` branches in the backend and iOS repositories derive respectively from frozen a4e49a48a2fad377f14125a24e58583ec54e5937 and f621cd7504b53199b1dd02a514ecd116ccee7a0e. Frozen refs and unrelated canonical edits remain untouched. Render read-only deployment inspection on December 1 confirmed production c51f06d9066bf1ceb129e1d334f080919c7f6c2c, live deployment completed November 30 12:47:25Z. No source has been deployed.

## Private Razer package

Owner-private archive (not committed/uploaded):
`/Users/otisyoung/Documents/Codex/2026-09-14/files-pasted-by-the-user-chaseingreen/razer-private-handoff-20261201/ChaseInGreen-native-amd64-20261201.tar.gz.aes`

11,578,896 bytes; SHA-256 `6df52e210b37fd0cc826da72aefceaefc14ae2d049d196df3ab1b9fa679cc697`.

All 1,522 original manifest entries verified unchanged; 1,532 payload entries including portable instructions. Encryption is AES-256-CBC with encrypt-then-HMAC-SHA256; round-trip and tamper rejection verified. The separate mode-0600 `.key` file must be transferred separately, never committed or included with the ciphertext. `Decrypt-Handoff.ps1` accompanies the archive. Windows execution itself remains untested on this Mac.

Existing non-secret source identity literals are preserved under the owner's explicit exception. Authentication requires verified JWT signature/issuer/audience and separate credentials and operation authorization; these literals alone cannot authenticate or submit broker actions. Their removal is a separate security architecture backlog item. No actual customer dataset, credential, token, production connection URL or database export is included. Original source migrations are source definitions, not database dumps. No new profiling, remote Razer access or configuration change occurred. Native qualification remains for the Razer using the supplied safety floors and network/DB guards.

## Confirmed causes and repairs

1. BrokerRoom published account selection before its awaited position read. Selection participates in `.task(id:)`; changing it could cancel that same task after lastRead was set. The replacement task could then skip the read for the freshness interval. Accounts and positions now finish acquisition before selection publication, with cancellation/session/visibility checks. This is a source-supported failure mechanism; owner-device reproduction/acceptance of the correction is still required.
2. The retained read coordinator let the creating consumer own cache publication and flight removal. Cancelling that consumer while a second consumer remained could lose caching, even when the joined request succeeded. Completion now belongs to the flight; consumers have independent cancellation. The last departing consumer cancels the request. Generation and flight IDs fence late completions. Cache remains bounded at eight entries with unchanged TTLs. Shared account, open-trade and IBKR health reads use this behavior; background cancellation preserves retained snapshots.
3. BrokerTradingSurface latched visibility true and launched an unowned reload task. It also directly called chart loading while a chart-key task could request the same data. Visibility now follows disappearance/foreground state, reloads use view tasks, chart loading has one owner, and Aqua instrument results commit only after lifecycle checks. This shared component also serves Kraken and Robinhood; no separate broker rewrite.
4. IBKR ingestion retained provider-observed, backend-received, generation and history metadata, but the generic BrokerAccountRead schema dropped those fields from serialization. Additive optional fields now preserve them. Current holdings no longer labels a last-seen observation as backend receipt. Missing provenance remains missing, never substituted with a fresh timestamp. iOS displays the separate observations and receipt times.
5. Positions had an unexplained empty List. Existing list/card hierarchy now identifies loading, failed reads, stale/unavailable evidence or fresh broker-confirmed emptiness. Existing shared card already presents ticker, quantity, basis, broker price/value/P&L/currency and valuation provenance; it is preserved.
6. Aqua onboarding link could appear while another provider was selected. It is now Aqua-specific. IBKR machine inventory is visible independently of the expandable new-enrollment section and still uses existing owner authorization. Enrollment does not claim a live session.
7. `/ibkr/sync` is a compatibility snapshot read, not a collection trigger. Its existing backend response explicitly says agents collect once per minute. Labels now say “Check uploaded Gateway status” and “Read latest uploaded snapshot.” No supported remote collection command was found; no new worker/session/polling was added. A broker-management return invalidates the room read without trying to run it while the room is hidden.

## Mac Personal vs Company evidence

Read-only Mac evidence at 2026-12-01 19:32:20Z: loopback Gateway auth returned authenticated/connected/established true, competing false. Existing service, agent and Java Gateway processes were running. Agent logs at 19:31:00Z and 19:32:01Z recorded accepted_complete uploads, two collected/two complete accounts. These acknowledgments are stronger than HTTP success but do not prove current iPhone rendering.

At 19:32:50Z, exact configured accounts ending 1141 and 5747 were discovered. First position pages contained respectively 3 and 2 positions with broker prices, market values and unrealized P/L. This was a point-in-time first-page inspection, not an assertion of current complete pagination or complete trade history. No owner payload is placed in the transfer package or repository.

Later bounded check at 22:13:27Z (17:13 ET) could not retrieve fresh summaries: the loopback auth endpoint returned HTTP 401, classified at 22:13:37Z. The earlier healthy session is not current connectivity proof. Fresh balances/history parity now requires normal owner Gateway sign-in at https://localhost:5000/ on the Mac, without reconnecting Chase credentials or touching the Razer. No restart, reauthentication or credential change was performed.

Mac INCLUDE_HISTORY=false and INCLUDE_MARKET_DATA=false. The former prevents new execution collection in that worker; Journal/Calendar cannot manufacture missing fills or closed-trade P/L from position changes. The latter disables supplemental market-data collection, not prices already supplied by portfolio positions. No setting was changed. Authorizing a bounded existing-agent history configuration and separately qualifying the provider's selected-account history window is needed for live execution-history parity.

Company/Razer enrollment and configuration were untouched. Its current live Gateway/worker/upload status is NOT VERIFIED from this Mac; old reported outages are not current evidence. Personal success does not establish Company freshness. Render's bounded `/ibkr/bridge` log query returned no matching records, so it did not independently establish live persisted account rows. No authenticated owner bearer session was acquired or impersonated. Backend serialization/persistence paths were tested with synthetic isolated fixtures; current production response rendering remains an acceptance gap.

## Measurements and tests

- Exact old coordinator fixture, 20 creator-cancel/joiner navigation-like cycles: 40 reads. Repaired: 20 reads; zero outstanding at end. This is 50% fewer synthetic acquisitions, not a measurement of production traffic.
- 20 enter/leave cancellation cycles: 20 requests, 20 cancellations, peak one request, zero outstanding. Owner/provider/account isolation, late completion fencing and background cache retention tested. No new timer/subscription added; app timers and physical view retention still need device instrumentation.
- Swift suite: 465 tests executed, one skipped, zero failures. A preexisting wiring assertion initially expected the old textual visibility guard; updated to verify the stronger foreground/cancellation guard. Negative log retained. Frozen-baseline fixture is test-only.
- Backend: 77 passed, one skipped, 25 warnings. SQLite in-memory fixtures; clean environment with dotenv disabled and DATABASE_URL=sqlite:///:memory:. No broker calls. Existing disposable-PostgreSQL-only case skipped; no claim of a new PostgreSQL qualification. Deprecation warnings remain.
- Both the untouched canonical project and separate recovery project built successfully with the ChaseINGreen scheme, Debug, exact connected iPhone 15 Pro destination. No compiler errors. AppIntents metadata warning (no AppIntents dependency) remains; do not call this warning-free. No install occurred.
- `/usr/bin/time -l` lifecycle-test invocation reported maximum resident set 328,433,664 bytes, including Swift build/test process costs. This is NOT iPhone RSS or backend RSS. No production memory reduction is claimed. Additional general memory profiling was deliberately not run.

Raw local logs and checksums: `/Users/otisyoung/Documents/Codex/2026-09-14/files-pasted-by-the-user-chaseingreen/ibkr-functional-recovery-20261201/`. Physical twenty-cycle measurements, actual iOS task/subscription retention, and isolated server-pressure attribution are outstanding; synthetic read counts do not satisfy those requirements.

## Capability/deficiency matrix (source inventory, not new live qualification)

I = source implementation; V = bounded live evidence this assignment; U = not live-qualified; N = no implemented path found. Existing execution matrix remains authoritative for separately qualified operations; this release changes no gates.

| Provider | Connectivity/discovery/balances | Holdings/price/P&L | History/Journal/Calendar | Sync and management / next gap |
|---|---|---|---|---|
| Aqua | I; prior owner acceptance, no new live reads | Account-specific official normalization I | Account-specific history I; no new parity test | Shared lifecycle correction; current manual engine preserved, no transaction test |
| IBKR | I/V Mac auth/discovery/accepted uploader; Company U | I/V first pages; response timestamps repaired | Execution ingestion/dedup/calendar I and tested; live agent history OFF | Minute uploader, read-only snapshot refresh; complete Chase execution sender not qualified; full provider search still unavailable for retained-position lane |
| Kraken | I encrypted independent connections | I snapshot/cost-basis provenance; physical Purse/Business U | I execution/ledger reconciliation; incomplete history stays explicit | Shared cancellation fixed; source-specific physical acceptance outstanding |
| Robinhood Crypto | I official crypto connection/normalization | I holdings/cash separation; live U | Order evidence I; full realized-history parity U | Crypto only; shared lifecycle fix, no equity scope or new execution claims |
| Coinbase | I account balance/client and sync service | I spot balance projection, price-dependent values; basis/P&L U | Order reads I; journal/calendar end-to-end U | No full qualified manual sender; not a carousel parity claim |
| Crypto.com | I Exchange client/sync source | I balance/ticker projection; live and P&L U | Order reads/source I; ledger/calendar parity U | Product/API/account compatibility needs dedicated qualification |
| Webull | Metadata/permission lane; authenticated adapter N in inspected paths | U | U | Official account-applicable integration and lifecycle qualification needed |
| Fidelity | Metadata lane; official account-applicable adapter N | U | U | No credential scraping or unsupported execution substitute |
| Trade The Pool | Reserved separate lane, adapter N | U | U | Official auth/data contract not verified; Aqua credentials never reused |

Source: `app/services/ibkr`, `app/services/crypto/{kraken_sync_service,robinhood_observation,coinbase_sync_service,crypto_com_sync_service}.py`, existing `docs/manual-execution-20261129/PROVIDER_CAPABILITY_MATRIX.md`, BrokerManagementPanel and BrokerTradingSurface. Provider support recorded in the existing matrix is distinct from implementation and this assignment's live evidence; no new external support claims.

## Physical acceptance / next authorized step

A separate release review/approval is required before installation or deployment. This branch includes the staged reliability baseline, not just a hotfix atop production: do not deploy it indiscriminately or treat prior memory gate as closed.

After a separately authorized in-place install, preserve credentials/data and test one item at a time:
1. Open Personal IBKR and exact account ending 1141; compare current Gateway quantities, tickers, values and observation/receipt times with the existing cards. Repeat for 5747. Never substitute Company.
2. Enter/leave during load 20 times, switch accounts/providers, open/close Positions and background/foreground. Capture requests, outstanding tasks, subscriptions, iPhone memory and final account identity; no hidden reads should remain, no lost successful shared response, no repeated loop.
3. Read latest uploaded snapshot; verify label does not claim a new collection. Confirm advancing timestamps only following actual uploader observations. Offline/stale and confirmed-empty are distinct.
4. Verify Company independently from its machine when owner available. Existing enrollment is separate from new enrollment and does not imply freshness.
5. Verify retained History/Journal/Calendar account scope. Newly collected fill parity remains blocked by Mac history setting/provider scope; do not infer executions from holdings. No changes without approval.
6. Confirm Aqua Sync→Manage, Kraken separate connections and Robinhood crypto retain existing functionality and entitlement boundaries. No broker mutations or authorization changes.

Physical PASS is not inferred from builds or unit tests. No release, activation, re-enrollment, history deletion, research collection or resource-plan change occurred.
