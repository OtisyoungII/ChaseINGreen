# Regression and physical acceptance register

Recovered 2026-11-29. No remediation authorized or performed. Requirements are grouped without discarding individual concerns. Original attachment IDs below resolve under `/Users/otisyoung/.codex/attachments/`; original supplied dates are not inferred from filesystem timestamps. Source paths resolve through root FEATURE_REGISTRY.md. Every OPEN/UNVERIFIED item stays open until evidence and owner physical acceptance exist.

## R01 — Replay / Trade Playback must be visible and usable after migration

- Original requirement: Owner Nov29 physical failure; earlier replay briefs a2242569, 77ad20cb; Pass2/3.
- Affected source: AdminAutoTraderView, AdminTradingLabView, AdminEpisodeReplayView, BrokerTradingSurface.
- Implementation evidence/status: Current dirty Admin chain exists; replay files untracked; release-source route absent; broker surface explicitly unavailable.
- Physical acceptance: **FAILED: owner cannot locate; replay memory experiment BLOCKED**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R02 — Rotation must not break layout or duplicate provider work

- Original requirement: Owner Nov29 failure; Pass2 551bb738.
- Affected source: project.pbxproj, BrokerRoomView, BrokerTradingSurface, CandleChartView.
- Implementation evidence/status: Both configurations permit landscape. Geometry/task source guards present; duplicate network/timer behavior not instrumented.
- Physical acceptance: **FAILED layout; resource ownership UNVERIFIED**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R03 — Preserve accepted three-surface broker room, environment, pull-forward and return selection

- Original requirement: 8f8b19ae; 34e01ba7; authoritative brokers-room.html.
- Affected source: BrokerRoomView.
- Implementation evidence/status: Accepted architecture retained; no redesign authorized.
- Physical acceptance: **Prior architecture accepted; current complete physical regression not passed**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R04 — Full-screen workspace and consistent accepted styling; no obsolete black panels or nested legacy navigation

- Original requirement: 551bb738; 2ffece03.
- Affected source: BrokerTradingSurface, TradingWorkspaceView, broker panels.
- Implementation evidence/status: Mixed legacy/new views still exist; presence alone not proof duplicate reachable UI.
- Physical acceptance: **UNVERIFIED**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R05 — Exact owner/provider/account/instrument/timeframe context; no account substitution

- Original requirement: Pass3 and approved 12a285d correction.
- Affected source: DashboardView, BrokerRoomView, TradingWorkspaceView, InternalWorkspaceAuthorization, KrakenConnectionSelectionPolicy.
- Implementation evidence/status: 12a285d preserved; context/generation guards exist.
- Physical acceptance: **Physical switching/restart verification incomplete**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R06 — Reuse normalized position cards; distinguish spot holdings from derivatives, preserve precision/freshness

- Original requirement: Pass3 5422fcc7 + position-card addendum.
- Affected source: NormalizedPositionCard, BrokerRoomView, OpenPositionsPanel.
- Implementation evidence/status: Shared card source exists; stale historical records not live truth.
- Physical acceptance: **UNVERIFIED current provider parity**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R07 — Manage Trade readable; only supported authorized actions, explicit confirmation, no hidden information taps

- Original requirement: Pass3 + execution-safety standard.
- Affected source: AquaTradeActivityPanel, TradeActionPanel, ManualExitConfirmationSheet.
- Implementation evidence/status: AquaTradeActivityPanel card-wide onTapGesture opens manager; explicit accessibility action exists but visual affordance needs review; not proof order submission.
- Physical acceptance: **OPEN affordance defect candidate; no execution tested**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R08 — Kraken Personal onboarding retains secure drafts through background; Done keyboard; optional names/classifications

- Original requirement: P0 draft/keyboard requests; 2ffece03.
- Affected source: BrokerManagementPanel, KrakenDraftPrivacyShield.
- Implementation evidence/status: 7705bf0 draft and 3866d28 keyboard commits present; no plaintext credentials inspected.
- Physical acceptance: **Retest required; existing Business preserved**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R09 — Search large Kraken universe with exact/prefix/recent/held/watchlist context

- Original requirement: 2ffece03.
- Affected source: WorkstationInstrumentBrowser.
- Implementation evidence/status: 2f9246d search work in history; complete coverage not physically verified.
- Physical acceptance: **UNVERIFIED**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R10 — Privacy shield only for sensitive background snapshots, not ordinary interruptions

- Original requirement: 2ffece03.
- Affected source: KrakenDraftPrivacyShield, ContentView.
- Implementation evidence/status: Notification observers register; lifecycle removal must remain checked.
- Physical acceptance: **UNVERIFIED physical**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R11 — No zero flashes, stale-as-live, invented P/L; human-readable time, numeric precision and provenance

- Original requirement: 2ffece03; What Chase saw request.
- Affected source: APIService, BrokerTradingSurface, position cards, TraderOSWorkspaceCard.
- Implementation evidence/status: Caches/retained truth and labels present; exhaustive render audit incomplete.
- Physical acceptance: **UNVERIFIED**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R12 — Account display names distinct from token names; preserve canonical identity and original provider labels

- Original requirement: Aqua naming and Pass3 requirements.
- Affected source: AquaAPIIntakeView, AccountOrganizationSheet, BrokerAccountsView.
- Implementation evidence/status: Naming/migration dependency remains separate; no production migration in audit.
- Physical acceptance: **Backend-dependent; not accepted**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R13 — Journal/Calendar canonical fills, partial exits, costs and cash flows; no deposits as profit

- Original requirement: Pass3; 2ffece03.
- Affected source: TradingCalendarView, TradeDetailView; trade_journal.py, trading_calendar.py.
- Implementation evidence/status: Shared recorded trade foundations exist; complete execution-to-playback route unverified.
- Physical acceptance: **UNVERIFIED**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R14 — Chart drawing create/edit/delete/restore; instrument/account/timeframe association

- Original requirement: Trading workflow audit; c618dc81.
- Affected source: CandleChartView, TradingWorkspaceView.
- Implementation evidence/status: Historical requirement recovered; exact persistence and post-migration route not established.
- Physical acceptance: **UNVERIFIED; do not label removed without evidence**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R15 — Historical entries/exits/protection/partials align with candles; simulated never real; future evidence hidden

- Original requirement: Replay requirements; Pass3.
- Affected source: EpisodeTradingChart, RecordedDecisionTimeline, AdminEpisodeReplayView.
- Implementation evidence/status: Decision replay source exists but not current tracked release; real trade playback distinct.
- Physical acceptance: **FAILED accessibility; playback behavior NOT TESTED**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R16 — Free public tools preserved; Discovery only authorized tiers; Gold never internal systems

- Original requirement: Owner tier restrictions; Free Discovery P0.
- Affected source: DashboardView, BrokerRoomView, AdminHomeView; server auth dependencies.
- Implementation evidence/status: UI and server both need independent verification; Admin operations require_admin.
- Physical acceptance: **No role changes; installed per-role acceptance NOT TESTED**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R17 — People, Research/Learning, My System and Observer identifiable navigation

- Original requirement: Current feature discoverability audit.
- Affected source: AdminHomeView, AdvancedAdminOperationsView, AdminUserDetailView.
- Implementation evidence/status: People explicit NavigationLink; research links exist; System diagnostics may not equal original My System; no standalone Observer label.
- Physical acceptance: **UNVERIFIED installed reachability**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R18 — Lazy account/market work; rotation itself zero provider reads; cancel delayed work

- Original requirement: 551bb738; resource audit.
- Affected source: BrokerRoomView, BrokerTradingSurface, TradingWorkspaceViewModel.
- Implementation evidence/status: Visible/task keys and generation guards exist; no complete rotation request trace.
- Physical acceptance: **UNVERIFIED; no leak conclusion from source alone**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R19 — Robinhood Crypto scope never implies total securities portfolio; preserve real connection controls

- Original requirement: Robinhood physical reports; Pass3.
- Affected source: RobinhoodConnectionView, BrokerManagementPanel.
- Implementation evidence/status: Crypto-only capability boundary must remain explicit; NVDA securities not invented.
- Physical acceptance: **Prior complaint retained; no new provider verification**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R20 — Evidence numbers need interpretation/baseline; WAIT is not market direction; no fabricated thresholds

- Original requirement: 2ffece03; direction/entry physical failures.
- Affected source: TraderOSWorkspaceCard, MarketIntelligenceExplanationButton.
- Implementation evidence/status: Presentation/calculation distinction retained; no intelligence adjustment in audit.
- Physical acceptance: **UNVERIFIED**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.
## R21 — Alerts/Confirm Trade remain accessible through explicit safe controls; no selection authorizes order

- Original requirement: Execution safety standard; Pass3.
- Affected source: ContentView notification destination, execution/approval views.
- Implementation evidence/status: Guarded notification workspace exists; not an execution grant.
- Physical acceptance: **No orders; complete route acceptance pending**.
- Verification required: explicit visible route, authorized role/account context, navigation/background/restart return, accessible controls; feature-specific result recorded without broker mutation.

## Priority and next authorized boundary

P0: release/source continuity for inaccessible replay; per-role access and exact account isolation. P1: rotation/layout, playback routes, explicit management affordances, lifecycle profiling. P2: visual consistency and cache efficiency after measured correction proposals are approved. No source edits in this audit. The original carousel must survive any approved remediation. No owner must rediscover these complaints.

## Remediation update — 2026-11-29

See [bounded remediation report](../../remediation-20261129/RESULT.md). Existing Admin decision replay recovered with explicit Broker Room navigation; paused replay timer removed; session-generation response guard added; short-landscape room now scrolls. All physical statuses remain OPEN/PENDING, including R01/R02. Gold real-trade playback and exact My System equivalence remain blocked by missing verified implementation, not silently substituted. Resource fixes preserve existing Razer route, last-good data and owner authorization. No deployment/install.

## R24 — Complete account-scoped manual execution survives navigation changes

- Requirement: November 29 owner correction: emergency management is a subset, not replacement for complete manual execution across authorized brokers.
- Implementation: local account-scoped manual management; existing Aqua ticket recovered in official preview mode; existing entry/supervised restrictions preserved. See `docs/manual-execution-20261129/IMPLEMENTATION.md` and provider matrix.
- Verified by mocked tests and canonical Debug build only; native trailing disabled, generic entry/amend preview not executable. No live activation or deployment.
- Lifecycle: no ML/Observer/Razer prerequisite, no automatic polling, durable one-shot intent and independent material readback; session/account response isolation.
- Physical acceptance: OPEN. Complete cross-provider execution NOT COMPLETE; missing adapters and account/provider qualifications explicitly recorded. Admin emergency restriction must not silently redefine existing customer execution permissions.

## R25 — PostgreSQL frozen expiry timezone / scaling / copy continuity
Requirement: persisted execution evidence must remain stable across PostgreSQL sessions/restarts; exact account scaling and copy lifecycle must not bypass risk or duplicate protection.
Source: broker_execution_service.cfd_frozen_hash; manual_account_risk; copy_qualification; existing manual previews and Broker Room controls.
Confirmed defect: equal timestamptz expiry instants hashed differently with different session offsets (16 initial PostgreSQL failures). Corrected by UTC canonicalization; 53 isolated PostgreSQL cases pass, including restart and concurrent copy claims. Shutdown verified.
Local scaling/mock qualification implemented; missing production economics and live entry/copy lifecycle remain OPEN. No activation/enrollment/deployment. Physical acceptance OPEN. Copy decision history and runtime pause remain unavailable because no live copier exists; explicit local UI does not imply otherwise. Full acceptance sequence: docs/manual-execution-20261129/LOCAL_QUALIFICATION.md.


## 2026-11-29 owner physical failure — broker workflow continuity (OPEN P0)

Owner reports broker discovery/search, individually selectable holdings/positions, independent Internal Workspace instrument/timeframe selection, and historical destinations inaccessible or restricted in installed 1.1 (15). Physical acceptance FAILED; successful builds do not close this issue.

Required: restore provider-supported full instrument discovery (not only owned assets); visible balances and selectable holdings/positions; preserve incoming account/instrument while allowing explicit in-workspace selection; functional recovery controls for incomplete context; chart/analysis independent of execution; explicit Orders/Activity/Recorded Trades/Journal/Calendar and real historical Playback where implemented. Preserve carousel, owner/account isolation, resource containment and disabled execution. No wholesale revert.

Confirmed source leads: Views/BatCave/BrokerTradingSurface.swift defaults non-Aqua/Kraken/Robinhood discovery to retained positions; TradingWorkspaceView.swift roomRouteStillSelected binds instrument identity to initial route and replaces workspace with text upon mismatch; BrokerRoomWorkspaceDestination validates non-Aqua/Kraken instruments only against retained positions and renders a text-only failure. These are investigation findings, not implemented corrections. Trace introduction in Git and existing provider search contracts before changes. Gold real-trade Playback remains unresolved and must not be substituted with Admin Decision Replay.

Acceptance still required: select account, search unheld ticker, select holding, change timeframe, enter/return Internal Workspace without dead end; verify provider/owner isolation and no execution. Backend release verification continues independently.


## 2026-11-29 Aqua physical acceptance — balances/isolation PASS, evidence presentation OPEN
Owner confirmed visible “Sync this Aqua account” succeeds. 317960 shows actual balance/equity/free funds/unrealized P&L and two BTC positions. 317961 at 12:13:45 PM ET and 317962 at 12:14:06 PM ET each show USD 10,000 balance/equity/free funds, zero unrealized P&L, and no 317960 positions. Physical balance display and account isolation PASS. No trading controls used.
Read-only production boundary evidence independently confirms positions_state=CONFIRMED_EMPTY, positions_count=0 and pending_orders_state=CONFIRMED_EMPTY for 317961/317962 at 17:13:45.177421Z / 17:14:06.412954Z. This is receipt time; provider_timestamp remains null. These observations are point-in-time, not indefinitely live.
Confirmed presentation defect: current_holdings.account_current_state handles Kraken/IBKR only. Aqua roster_state supplies last_successful_sync and stale, but no broker_current_state snapshot_fresh/max_age/current_holding_count. BrokerRoomEvidencePolicy requires those fields; therefore fresh successful Aqua sync is labeled unverified and confirmed-empty is labeled unavailable. Do not weaken general freshness checks or infer empty from missing rows. Correction pending; successful ingestion must be preserved.
Journal/Calendar physical verification pending. Broker search/workspace and manual execution acceptance remain OPEN. Production candidate 743c0c98d5efde39f251fef8349309cf62da9006 is live; no additional backend revision authorized by this acceptance result.


### Physical Calendar recovery — 2026-11-29 12:16 PM ET
Owner confirms selected-account monthly Calendar for 317960: 18 closed trades, 4 wins/14 losses, 22% rounded win rate; November 28 -$10.76, November 29 -$12.83, total realized -$23.59. Balance $9,976.41 and earlier unrealized $115.98 reconcile to equity $10,092.39. Monthly selected-account Calendar PASS; All History, all-account views, individual day details, Journal UI and real historical Playback remain OPEN. Read-only production query confirms 18 distinct linked Journal records for these 18 closed trades, all scoped by matching owner and canonical account. No unrelated historical records modified.

### Local direct-navigation repair — physical acceptance pending
Existing Broker Room now has bordered Positions, Aqua Admin Orders and History controls immediately below account selection. Every exact official Aqua position has a visible Manage button into the existing ManualPositionManagementView with its distinct provider position ID; same-symbol positions do not collapse. Management performs one authorized read on entry, never automatic mutation, and reports an absent selected target without substituting another. Other providers retain existing capabilities; no unsupported execution claimed.
Internal Workspace instrument changes no longer invalidate unchanged account authority; owner roster/connection and delayed-response guards remain. Catalog reload is an explicit button. Existing public/venue discovery and true historical Playback restoration are not complete. Source: BrokerRoomView, ManualPositionManagementView, NormalizedPositionCard, BrokerTradingSurface, TradingWorkspaceView, InternalWorkspaceAuthorization, ManualPositionManagement. No additional worker or persistent dataset. Local navigation/isolation tests: 19 passed; canonical connected-iPhone Debug build passed. All new controls require physical acceptance.
Backend receipt/completeness/currency projection repair eb2f99d is separate and NOT deployed. Aqua ingestion/evidence tests: 73 passed; mocked manual/risk/copy regressions: 98 passed. Mock success is not live execution qualification.

## Original manual Aqua editor recovery — 2026-11-29 (OPEN physical/live acceptance)
Owner rejected Manage Live Exposure as a substitute for original editor. Original AquaPositionManagementSheet remains in Views/BatCave/AquaTradeActivityPanel.swift; local official adapter now reuses its editable protection and partial/full-close Form. Official review is intercepted before any legacy transport. Exact account/position routing uses fresh context; multiple BTC targets remain separate. Native trailing/batch operations are not qualified. Drafts survive ordinary backgrounding; results/confirmations expire.
ManualPositionManagementView previously disabled editing using server submit authority. Local changes separate editing/review from confirmation and show specific per-operation reasons. Live confirm remains disabled without current action authority. Backend candidate b7f881b adds read/compile-only qualification, no durable intent/grant/mutation; not deployed. Previous eb2f99d receipt/currency/confirmed-empty projection is included in ancestry.
Quick Trade Entry (Tools/TradeEntrySheet.swift) exists but retains legacy Aqua transport and a crypto filter excluding Aqua CFD accounts. The existing official AquaMarketEntrySheet ticket branch is preserved; full Quick Trade bridging/entry dispatch remains OPEN. TradeActionSheet Edit Trade modifies stored records, not broker positions; do not wire it as live mutation. No feature marked complete from code existence.
Tests: 184 backend, 21 focused iOS passed; canonical iPhone Debug build passed. New editor not installed pending production qualification endpoint. Provider-recorded FULL account access for all three bindings does not prove token mutation scope; token permissions remain unknown, trade_authorized false, action grants and new-entry risk proof absent. Live controlled acceptance requires separate explicit authorization. No order/broker mutation performed.

## Owner-directed retirement of redundant Internal Workspace — 2026-11-29
Owner explicitly removed the redundant Internal Workspace navigation/prerequisite, not the accepted Broker Room carousel or universal market analysis. Dashboard Analyze Trade and grouped-trade analysis now route to existing MarketDetailView with exact position/account/connection/instrument context. Broker Room's Internal workspace link and black prerequisite destination are no longer reachable. Admin's automatic internal-workspace shortcut existed only in unrelated uncommitted Admin changes; it is removed locally without staging the other Admin edits. Committed Admin source already has no such route.
Broker catalog selection updates the existing Trade Home market-selection key; no account authority follows the symbol. Existing chart retains timeframe preference and returns timeframe changes to the broker surface. General unscoped market analysis remains available without a connection. Exact management routing/authorization and existing sync/Calendar are preserved. No new workspace/selector/chart/state singleton introduced. Three new navigation/official-transport regression tests pass; physical acceptance remains OPEN.

## Account-selection crash — November 29, 2026
Physical acceptance FAILED on the initial da083a3 install. Device report ChaseINGreen-2026-11-29-125101.ips showed main-thread EXC_BAD_ACCESS/KERN_PROTECTION_FAILURE in the stack guard, with BrokerRoomView.details account navigation on the stack. The initial row-only AnyView boundary did not fix it: owner reported another crash; report 130925 showed the same stack exhaustion while eagerly constructing ManualPositionManagementView for the Orders NavigationLink. No Orders tap was necessary. This is a view-construction failure, not failed broker authentication. Exact underlying Swift compiler/runtime defect is not established.
Correction: concrete BrokerRoomContent evaluation boundaries separate expanded room details and selected-account navigation construction; position-row type erasure bounds its destination type. Geometry, controls, account identity, sync and execution permissions are unchanged. No replacement interface. Canonical Debug build passed; eight selected navigation/manual tests passed. In-place 1.1 (15) update on Otis iPhone 15 Pro; owner confirmed “passed the crash point.” Account selection physical PASS; position editor, return navigation and repeated switching remain OPEN. Prior failed attempt remains recorded.
No production deployment, account grant, broker order or mutation. Backend b7f881b remains undeployed; it supplies evidence projection and non-mutating qualification, not execution activation.

### Advanced Aqua editor recovery — owner correction, November 29
Account selection and basic editor input physically PASSED. Advanced Manage Trade recovery remains OPEN. Historical AquaPositionManagementSheet found through cdc7e3b/09c824c and b5f005b; official adapter omits live price/instrument/related targets. No stop-price dial located in available Swift history; do not label a new control as recovered. Old cross-account bulk routing must not be restored. See docs/manual-execution-recovery/ADVANCED_EDITOR_PROVENANCE.md. Draft stop input is not broker-confirmed protection; no amendment submitted.

### Calculated Aqua protection recovery — 2026-11-29, physical acceptance OPEN
Reused the existing AquaPositionManagementSheet (not a replacement). Official adapter now decodes provider currentPrice/profit/netProfit, reads exact account context while visible/foreground at the historical ten-second cadence, obtains existing account-scoped instrument metadata, and supplies same-symbol related positions. Receipt timestamps—not render time—control stale calculations. Background/dismissal cancel the task; user draft initialization remains once-only. No persistent research data or new observer.
Historical percentage arithmetic populates existing SL/TP fields; current-price fallback to entry was removed. Historical P/L ratio estimator requires fresh price, entry, gross P/L and account currency for official accounts, is labeled approximate, and reports unavailable instead of inventing values. Fees/gaps are not guaranteed.
Official bulk scope lists exact same-account native targets and performs per-position read qualification only; no batch submission/approval. Existing single-position confirmation stays separate. Historical panel's related targets are now filtered to selected account, and its legacy dispatch rejects mixed account/connection scope. Obsolete routing is not used by official adapter.
12 focused Swift tests passed, canonical physical-iPhone Debug build passed. In-place 1.1 (15) install/launch succeeded. Owner demonstration requested; not physically accepted yet. b7f881b qualification endpoint remains undeployed; no claim that review or live management is operational in production. No broker mutations or new execution grants.

### Physical PARTIAL PASS and reactive calculation correction — November 29
Owner confirms historical layout closer, but percentage changes did not calculate prices. Root cause: Stepper state had no calculation binding; separate Set button was required. Official adapter also invalidated fresh position evidence when subsequent catalog loading failed. Corrected with bidirectional percentage/price bindings, 0.1% steps, decimal keyboards, local break-even draft, independent/combined estimates, profit/giveback and projected-equity estimates. Preserves historical percentage and broker P/L ratio arithmetic with explicit freshness/currency prerequisites; no new contract multiplier or execution authority. Metadata failure now reports constraints unavailable without discarding a valid position receipt. Missing provider price/P&L remains unavailable.
11 focused local tests passed (fine-step BUY/SELL round trips, unavailable evidence, independent-position estimates, equity impact, account/session isolation); canonical Debug build passed. In-place 1.1 (15) update installed/launched on Otis iPhone 15 Pro. New physical calculation test pending; do not mark complete. Estimates exclude future costs/gaps and hold other exposure unchanged. Draft input is not broker-confirmed protection. No production deployment or broker mutation.

### Copy Trader physical qualification — new-entry request withdrawn, November 29
Owner withdrew BTCUSD new-entry preview due to extension; no order parameters are needed. Existing CopyTraderQualificationView now exposes read-only selected-account/BTCUSD minimum-step checks through existing authenticated context/catalog routes. New-entry preview control is disabled. Existing positions are counted as exposure, never converted to copy events. Direct/Intelligent remain distinct local modes. Start/Pause/Stop are visible and disabled with specific reasons: no live copier or activation exists. No enrollment or account/credential change.
Current backend copier is an offline planner plus existing durable preview ledger; live master event source, follower mappings and full entry lifecycle remain missing/unqualified. Do not report operational copying. Aqua official public rules permit copying legally owned accounts subject to all trading rules; account-specific program/risk/API permissions still require verification.
175 local mocked tests passed across copy routing, per-follower risk, manual management/exit, protection state/intelligence and persistence. Giveback tests cover partial realizations vs price retracement, quantity changes, cycle identity, stale evidence and acknowledgment vs confirmed protection. This does not prove live Auto Trader protection. Canonical Debug build passed, in-place iPhone install/launch succeeded. Fresh account/minimum-step results pending authenticated physical read; no 0.01 support claim. Research and Auto Trader remain off.


## Manual execution and sizing acceptance — 2026-11-29 follow-up
Owner requires original Quick Trade/Manage interfaces and per-account quantities. Existing official ticket now supports server Calculate Size, frozen exact review, confirmation, and unresolved-order readback; Quick Trade preserves canonical account/connection and avoids legacy submission for official bindings. Source: TradeEntrySheet.swift, AquaTradeActivityPanel.swift, APIService+ManualManagement.swift, ManualPositionManagement.swift. Tests: six model/isolation cases, iPhone Debug build succeeded. OPEN: physical review, live provider compatibility, qualified production risk evidence and explicit activation. No install or mutation in this follow-up; earlier physical editor acceptance remains partial.


## Copy Trader visible route — implementation corrected, physical OPEN
The previously globe-nested Copy Trader destination is now a direct labeled bordered Broker Room toolbar control. Tools menu also has a visible label. Existing Admin restriction, eligible roster and protection editor unchanged. iPhone Debug build and six authorization/model tests pass. No installation or live execution; owner acceptance remains required.

### Scoped manual authorization — November 29, 2026

Existing Broker Room → Aqua → selected position management now provides explicit Review authorization, Check manual authorization and Revoke controls. Exact account/connection/position/action, 15-minute scope, owner token-rights attestation, saved scope distinct from server activation; every trade still requires exact-action confirmation. Backend `/match-trader/manual-management/authorization/*` required; no new workspace, polling timer or research dependency. Two Swift isolation tests and canonical Debug build pass; App Intents metadata warning remains. Physical authorization/management acceptance remains pending; no installation or broker mutation in this change. Existing 317960 quantity/entry/current price/broker unrealized and net P/L physical PASS is preserved.


## Manual operation review — November 29, 18:54 EST failure (OPEN)
Physical acceptance failed: owner could not reach permission review; RATE_LIMITED,
stale context, incorrect partial presets, gates OFF and scope NOT_GRANTED.
Recovered Aqua editor and account data acceptance remain preserved, not revoked.

Repair: existing editor selects exact account/position/action draft and returns to
its integrated permission section; permission, exact order confirmation and broker
result remain distinct. No automatic submission. Existing broker ticket exposes
BUY/SELL/Add Position; closures stay exact-position operations, never opposite entries.
Partial presets display actual executable quantity/percent (0.05: 0.01=20%,
0.03=60%, 0.04=80%) and populate the quantity field. Account and connection IDs
are collapsed in administrative details; exact target remains in confirmation.
Retained evidence keeps original timestamps. Parent context seeds the editor;
visible editor refresh interval is 30s, not 10s. No new background worker.

Backend candidate coalesces only passive successful display snapshots (10s TTL,
16 keys, 4MiB serialized total, 512KiB/entry); boundary rechecked on each request,
authorization recomputed, no database persistence. Explicit execution checks and
post-action reconciliation never use this cache. Expired entries evict on access.

Evidence: 148 backend tests; 10 focused Swift tests; canonical iPhone Debug build
passed (existing AppIntents metadata warning). Tests do not prove broker execution
or physical acceptance. See backend docs/manual-execution-20261129/1854-workflow-repair.md.
Physical status: FAILED original build; replacement acceptance PENDING. Required:
select exact position → partial preset → review permission without submitting;
verify actual quantity, scope and separate confirmation. Then explicit owner-approved
activation and live exact-operation acceptance with independent broker readback.
Copy Trader/Auto Trader OFF; no broker mutations performed.


## Persistent manual account authorization — local repair, physical acceptance OPEN
Owner requires normal manual trading without repeated Codex conversations or per-operation administrative grants. Existing manual screen now offers explicit account-level permission scopes, reuses saved permission, and exposes revocation. Account/connection, action subset and credential expiry remain enforced; every transaction still requires fresh server validation and explicit confirmation. Exact-target grants remain supported. Source: ManualAuthorization.swift, APIService+ManualManagement.swift, ManualPositionManagementView.swift. Five Swift authorization tests and canonical iPhone 15 Pro Debug build passed. Not installed or broker-accepted; backend account-scope support and separately approved activation required. No orders or automation activation.

## New Trade discoverability and copy ticket — November 29, 2026
Owner failure: no visible entry ticket from Trade Home, Broker Room or chart. Implemented explicit New Trade routes to the existing ticket with exact account/instrument context and no substitution. Existing copy draft lifecycle is reused, not presented as enrollment; follower selection blocks master-only submission. Internal versus provider blockers documented, no gates relaxed. Physical acceptance OPEN; live manual entry/protection and full copied lifecycle remain NOT QUALIFIED. No broker submissions.


## November 30 — account authorization display and independent follower ticket fields
Existing ManualPositionManagementView clears transient permission display on background; local repair reloads the persisted account grant on foreground without issuing a new grant or polling broker state. Owner-reported “not allowed” remains recorded; production317962 ACCOUNT grant was subsequently confirmed saved05:05:23EST. Other grants unchanged. No claim this explains every historical409.
Existing New Trade → CopyEntryReviewSection now supports independent follower direction, Market/Limit/Stop, quantity/ratio, entry price and SL/TP. Existing account-scoped backend review supplies eligibility/errors; mandatory stop is identified as Chase policy. Selection/owner/master changes cancel and discard stale results. No alternate editor, execution sender or copy activation added.
Physical acceptance OPEN: verify foreground restores saved status, each follower draft remains independent, changed account invalidates reviews and partial eligibility never appears as submitted execution. Canonical Debug build passed;14 focused Swift tests passed. Not installed during this pass. Backend pending-fill correlation, economics and live copy recovery remain blockers. No broker operations performed.


## November 30 — coordinated account lifecycle and request admission repair
Existing Broker Room, Copy Trader and New Trade reuse the authoritative account roster and lifecycle revision; reconnect preserves UUID without inheriting revoked grants. Exact account/owner guards remain server-side. Background reads are bounded; explicit read verification is coalesced and cannot imply execution. No new screen, worker, research destination or migration. Implementation, limitations and evidence: ACCOUNT_LIFECYCLE_INTEGRATION_20261130.md (iOS docs / backend docs/manual-execution-20261129). Backend 248 passed + isolated PostgreSQL 90; Swift 54; canonical iPhone Debug built. NOT deployed/installed or physically accepted. Partial-close session evidence, full copy dispatch/pending-fill recovery and account economics remain open.


## Physical account-data PASS — 2026-11-30 07:16:01 EST
Owner verified317960 balance9900.69/equity9901.95/free5457.55/unrealized1.26 and individual position cards/Manage buttons on ee112ec with e38f541. Production closed history reconciles four new exact-position closures totaling-92.02; today's recorded net-75.72. Existing account permission remains valid;05:01 screenshot is historical only. Three new0.05 positions retained independently. Manage editor and execution acceptance remain OPEN; no partial fill inferred from counts. Full evidence: backend docs/manual-execution-20261129/RELEASE_E38F541_EE112EC.md.


## Manage-after-Sync admission correction — November 30
Production07:16:03 Sync returned200;07:16:18 and07:16:22 management/context returned409 while authorization/status returned200. Reproduced local cause: owner Sync spends five reads; default passive context permits at most four total rolling reads and is denied. Explicit editor open/Verify now passes interactive=true through the existing endpoint. Timed historical-editor refresh defaults false; no polling or limits increased. Shared bounded context cache still suppresses duplicate reads; current grants are rechecked and execution confirmation/reconciliation remain independent. 85 backend regressions and canonical iPhone build passed. NOT yet deployed/installed/physically accepted. This fixes editor admission after Sync, not the separate whole-sequence twenty-read contention limit. No grants/gates/broker changes.


## OPS-20261201 — Owner physical reliability failures

All owner-reported failures remain open: rejected partial-close false unresolved state; selected-account adaptive sync and capacity; Aqua Analyze rate limit; Kraken Purse stale; Kraken Business missing fields/isolation; Robinhood Sync/holdings and wrong broker text; IBKR timestamps; indicator/timeframe crashes; complete manual lifecycle/economics; Copy Trader lifecycle/mapping; RSS attribution; staged portfolio capacity; twelve-step physical acceptance. No build or synthetic test closes physical acceptance. See docs/operational-reliability-20261201/REGISTER.md and OWNER_REQUIREMENTS.md for individual requirements, evidence and affected components. No deployment, installation or live execution authorized.

Final staged1/2/5synthetic results and unresolved physical/provider gates: [operational summary](../../operational-reliability-20261201/SUMMARY.md). No deployment or installation; physical acceptance OPEN.

## December 9 — Manual trading platform integration
Release branch lacked nine existing Aqua/reliability commits. Integrated on a separate branch as c6afc3d, preserving public subscription/access policies and original dirty worktrees. Native macOS UIKit/input/navigation build blockers repaired; desktop sandbox outgoing-network entitlement added. iOS/iPadOS and signed native macOS builds pass;214 backend tests and104 Swift tests pass. Native login shell opens; authenticated desktop session and broker-confirmed owner lifecycle acceptance remain OPEN/NO-GO. Auth0 macOS logout allowlist and missing Apple server notifications are separately documented approval/qualification items, not silently changed. See docs/manual-platform-qualification-20261209/RESULTS.md. No deployment, Apple release, grant change or broker submission.
