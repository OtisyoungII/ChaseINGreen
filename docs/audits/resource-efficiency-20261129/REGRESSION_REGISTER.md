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
