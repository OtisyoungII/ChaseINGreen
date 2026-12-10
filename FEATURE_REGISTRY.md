# ChaseInGreen feature registry

Audit baseline: 2026-11-29. This is a continuity register, **not a completion certificate**.

## Scope and evidence

Canonical iOS: `/Users/otisyoung/Documents/ChaseINGreen`, HEAD `6653744a2ff72278f51fcfd8d069812196ea6e2e`, including preserved dirty/untracked work. Backend audit candidate: `e2b36fbac314d44e3cb046f7c925143f677aa354`; deployed baseline: `349d2c687283254f4205f3b4e1822c03de6e332d`. Installed iPhone reports 1.1 (15); version alone does not establish binary source SHA. Backend router paths below are relative to `app/routers/`; iOS paths relative to `ChaseINGreen/`.

Physical acceptance is FAILED for Replay reachability and rotation/layout, per owner. Source presence, successful tests, and a successful build are separate evidence classes. UNVERIFIED is not working and not necessarily missing. This initial register covers feature families and inventories every current Swift view and backend router; exhaustive per-control and per-role physical tracing remains open.

## Maintenance contract

Every future layout PR must update this registry and preserve approved visible access. Record old/new route, role checks at UI and server, owner/account context, resource lifecycle and physical result. Use explicit accessible Buttons/NavigationLinks. Ordinary informational text, P&L and balance labels cannot hide actions. Selection does not authorize execution. Gold never inherits Admin systems from shared layout. No feature may be marked accepted solely from source/tests. Do not silently merge real playback, simulated episode replay and decision replay.

See [physical regression register](docs/audits/resource-efficiency-20261129/REGRESSION_REGISTER.md) and [resource audit](https://github.com/OtisyoungII/ChaseINGreenPY/blob/78733b7eac1d56ed27e2492deb4916073a00ac2a/docs/audits/resource-efficiency-20261129/RESOURCE_AUDIT.md).

## Access, profile, subscriptions

- Purpose: Access, profile, subscriptions.
- Implementation: `ContentView.swift; Views/SubscriptionPaywallView.swift`.
- Visible route: Entrance / account / Gold controls.
- Required entitlement: Authenticated owner; paid and privileged access resolved separately.
- Backend dependencies: `me.py; app/auth; subscription verification`.
- Database/storage: app_users; no credential content in this registry.
- Memory, initialization and cleanup: AuthSessionCoordinator and AppRefreshCoordinator; session restoration, logout clears runtime.
- Implementation / physical status: Source present; purchase/restore not tested in audit.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Trade Home / market search / watchlists

- Purpose: Trade Home / market search / watchlists.
- Implementation: `Views/DashboardView.swift; Views/WatchlistView.swift`.
- Visible route: Authenticated root; ticker search; Watchlist button.
- Required entitlement: Free retains permitted public data; Discovery excluded; higher roles capability-gated.
- Backend dependencies: `quotes.py; market_data.py; watchlists.py`.
- Database/storage: watchlists; quotes/candles cached, not assumed durable.
- Memory, initialization and cleanup: APIService quote/candle caches; view tasks; refresh coordinator.
- Implementation / physical status: Present; owner reports navigation regressions; no full physical pass.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Broker Room / integration rooms

- Purpose: Broker Room / integration rooms.
- Implementation: `Views/BatCave/BrokerRoomView.swift; Views/BatCave/BrokerTradingSurface.swift`.
- Visible route: Dashboard → Broker Room; rotate and enter closest surface.
- Required entitlement: Gold customer capabilities; internal workspace separately restricted.
- Backend dependencies: `broker_accounts.py; broker_workspace.py; account_workspace.py`.
- Database/storage: broker_accounts; broker_connections; logged_trades; broker_truth_events.
- Memory, initialization and cleanup: 30-second foreground refresh; visible account surface tasks; account-generation guards; chart cache eight entries.
- Implementation / physical status: Accepted carousel architecture preserved; end-to-end current physical acceptance FAILED.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Universal / All Positions

- Purpose: Universal / All Positions.
- Implementation: `Views/BatCave/BrokerRoomView.swift; Views/BatCave/NormalizedPositionCard.swift; Views/BatCave/OpenPositionsPanel.swift`.
- Visible route: Broker Room toolbar → Universal → Inspect / Analyze.
- Required entitlement: Owner-scoped account roster; internal diagnostics separately gated.
- Backend dependencies: `unified_portfolio.py; broker_portfolio.py; trades.py`.
- Database/storage: logged_trades and normalized account truth; not another financial ledger.
- Memory, initialization and cleanup: Room-owned account/position arrays; filtered by canonical/provider/connection identity.
- Implementation / physical status: Universal exists; literal All Positions destination not independently located; stale/spot semantics need physical verification.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Broker onboarding and account organization

- Purpose: Broker onboarding and account organization.
- Implementation: `Views/BatCave/BrokerManagementPanel.swift; Views/BrokerAccountsView.swift; Views/AquaAPIIntakeView.swift; Views/RobinhoodConnectionView.swift`.
- Visible route: Room → connection management / Account records & settings / Name & group.
- Required entitlement: Owner isolation; provider-specific supported capability, no inferred execution.
- Backend dependencies: `broker_connections.py; broker_accounts.py; crypto_brokers.py; ibkr.py; match_trader_readonly.py; robinhood_readonly.py`.
- Database/storage: broker_connections; broker_accounts; intake/boundary/IBKR state.
- Memory, initialization and cleanup: Secure credential drafts and privacy shield; account refresh; no credentials copied into audit.
- Implementation / physical status: Personal/Business draft and keyboard requirements retained; Aqua activation suspended; no live onboarding tested.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Market analysis / charts / Internal Workspace

- Purpose: Market analysis / charts / Internal Workspace.
- Implementation: `Views/TradingWorkspaceView.swift; Views/MarketDetailView.swift; Views/CandleChartView.swift`.
- Visible route: Analyze instrument; explicitly gated Internal workspace.
- Required entitlement: InternalWorkspaceAuthorization; market-first customer surfaces distinct.
- Backend dependencies: `trader_os.py; market_data.py; pre_trade.py; quotes.py`.
- Database/storage: MLTrainingEvent where analysis persisted; candle caches; annotations persistence not fully traced.
- Memory, initialization and cleanup: TradingWorkspaceViewModel static caches eight contexts; APIService caches; cancellation/generation guards.
- Implementation / physical status: Account-context repair 12a285d preserved; orientation/layout physical FAIL; drawing restoration unverified.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Discovery

- Purpose: Discovery.
- Implementation: `Views/OpportunityScreenerView.swift`.
- Visible route: Trade Home / Broker Room → Discovery.
- Required entitlement: Gold/Secret/Admin only, endpoint enforcement required; no Free access.
- Backend dependencies: `opportunity_screener.py; trade_opportunities.py`.
- Database/storage: ml_training_events and outcome records where enabled.
- Memory, initialization and cleanup: Bounded screener worker/cache; frontend navigation does not control server lifetime.
- Implementation / physical status: Existing entitlement repair/release continuity must remain tracked; no runtime role acceptance in this audit.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Journal / Calendar / recorded trades

- Purpose: Journal / Calendar / recorded trades.
- Implementation: `Views/TradingCalendarView.swift; Views/TradeDetailView.swift; Views/TradeLogViewModel.swift`.
- Visible route: Room → Journal & performance; account-specific recorded history.
- Required entitlement: Authenticated owner; account scoped.
- Backend dependencies: `trade_journal.py; trading_calendar.py; trades.py; trade_stats.py`.
- Database/storage: logged_trades; trade_journal_entries; IBKR execution evidence; no separate calendar ledger assumed.
- Memory, initialization and cleanup: View fetches/decoded history; canonical trade references; history pagination/resource bound not fully verified.
- Implementation / physical status: Present; chart-marker and playback reachability not established.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Confirm Trade / management controls

- Purpose: Confirm Trade / management controls.
- Implementation: `Views/TradeActionPanel.swift; Views/ManualExitConfirmationSheet.swift; Views/RobinhoodConfirmTradeView.swift; Views/BatCave/ExecutionPanel.swift`.
- Visible route: Explicit supported action controls only; informational cards must not execute.
- Required entitlement: Existing provider/account authorization and exact confirmation; no audit execution.
- Backend dependencies: `execution.py; trade_approval.py; position_management.py; robinhood_execution.py`.
- Database/storage: broker_execution authority/reconciliation records; logged_trades.
- Memory, initialization and cleanup: Request/readback state; no action invoked in audit.
- Implementation / physical status: No execution acceptance claimed; AquaTradeActivityPanel card-wide Manage gesture requires affordance review.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Observer

- Purpose: Observer.
- Implementation: `Views/AdvancedAdminOperationsView.swift; Views/AdminBrokerActivityView.swift`.
- Visible route: Admin → System diagnostics / broker activity; no standalone Observer label found.
- Required entitlement: Admin endpoint dependency; Secret access must not be assumed from shared shell.
- Backend dependencies: `admin_operations.py; app/services/broker_observation_runtime.py; broker_observation_pipeline.py`.
- Database/storage: broker_truth_events; ml_training_events; worker/config/lease tables.
- Memory, initialization and cleanup: Canonical sequential server worker; operates independently of UI; enrollment and lease controls.
- Implementation / physical status: Backend operational evidence exists; owner cannot infer discovery from diagnostics naming; no standalone physical navigation pass.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Auto Trader

- Purpose: Auto Trader.
- Implementation: `Views/AdminAutoTraderView.swift; Views/AdminTraderCockpit.swift`.
- Visible route: Admin → Auto Trader.
- Required entitlement: Admin server routes; no Gold internal access; real execution remains unauthorized.
- Backend dependencies: `admin_operations.py; app/services/trading_lab.py`.
- Database/storage: ml_training_events material lab/episode state; authority separate.
- Memory, initialization and cleanup: View reads; simulation and observers may run server-side without screen.
- Implementation / physical status: Current dirty navigation differs from release; no live execution enabled.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Trading Lab

- Purpose: Trading Lab.
- Implementation: `Views/AdminTradingLabView.swift`.
- Visible route: Admin → Auto Trader → Trading Lab · live simulations (current working tree).
- Required entitlement: Admin backend; do not infer Secret endpoint access.
- Backend dependencies: `admin_operations.py; app/services/trading_lab.py`.
- Database/storage: Bounded current state + material episode/decision/exit events; raw archive route.
- Memory, initialization and cleanup: Existing observer, research working set, optional archive; no second worker needed.
- Implementation / physical status: View UNTRACKED; release 1.1(15) source inspected lacks navigation link; physical inaccessible.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Decision Replay / episode Replay

- Purpose: Decision Replay / episode Replay.
- Implementation: `Views/AdminEpisodeReplayView.swift; Views/RecordedDecisionTimeline.swift; Views/EpisodeTradingChart.swift; Models/EpisodeReplay.swift`.
- Visible route: Trading Lab → Episode History & Replay → episode (working tree only).
- Required entitlement: Admin owner-scoped replay endpoint.
- Backend dependencies: `admin_operations.py /trading-lab/{episode_id}/replay; app/services/episode_replay.py`.
- Database/storage: Reads retained ml_training_events; no synthetic missing candles; no broker mutations.
- Memory, initialization and cleanup: In-memory episode/candle projection; 100ms replay loop; pauses on disappear; paused loop still wakes.
- Implementation / physical status: Key files UNTRACKED; physical FAILED/inaccessible; no Play/Pause memory acceptance.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Trade Playback / historical chart execution replay

- Purpose: Trade Playback / historical chart execution replay.
- Implementation: `Views/BatCave/BrokerTradingSurface.swift; Views/TradingCalendarView.swift; Views/CandleChartView.swift`.
- Visible route: Room explicitly says playback unavailable here; journal/calendar does not prove playback route.
- Required entitlement: Customer recorded trades vs internal simulation must remain distinct.
- Backend dependencies: `trading_calendar.py; trades.py; execution/history providers`.
- Database/storage: Recorded fills, partial exits, protection, timestamps; missing candles unavailable.
- Memory, initialization and cleanup: Historical data projection; complete playback resource lifecycle UNVERIFIED.
- Implementation / physical status: Disconnected/unavailable in current room. Do not substitute Decision Replay for real-trade playback.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Research & Learning

- Purpose: Research & Learning.
- Implementation: `Views/MLLearningLabView.swift; Views/TradeIntelligenceCenterView.swift`.
- Visible route: Admin → learning lab / Discovery outcomes & Trade Intelligence.
- Required entitlement: Admin/internal authorization; no Gold exposure.
- Backend dependencies: `ml_insights.py; ml_observer.py; ml_outcome.py; app/services/ml_learning_engine.py`.
- Database/storage: ML event/outcome/model/prediction tables; optional research archive.
- Memory, initialization and cleanup: Training can load full joined datasets; not proven active; Razer storage does not bound all RAM.
- Implementation / physical status: Source present; no physical acceptance; old historical training rows still consume storage.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## My System / System diagnostics

- Purpose: My System / System diagnostics.
- Implementation: `Views/AdvancedAdminOperationsView.swift`.
- Visible route: Admin → Sources, watch preferences & diagnostics; exact My System label not found.
- Required entitlement: Admin; system preferences not execution authority.
- Backend dependencies: `admin_operations.py; admin_dashboard.py`.
- Database/storage: admin_observation_config; derived diagnostics; existing preferences.
- Memory, initialization and cleanup: Request-based diagnostics; observer resources remain server-side.
- Implementation / physical status: Possible renamed/disconnected requested feature; equivalence to original My System UNVERIFIED.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## People

- Purpose: People.
- Implementation: `Views/AdminHomeView.swift; Views/AdminUserDetailView.swift`.
- Visible route: Admin → People · access & activity.
- Required entitlement: Administrative user-management authorization, not customer Gold.
- Backend dependencies: `admin_users.py; admin_dashboard.py`.
- Database/storage: app_users; product events where enabled.
- Memory, initialization and cleanup: Loaded user array with displayed page limit 30; display limit not proof bounded API payload.
- Implementation / physical status: Visible current working-tree NavigationLink; installed access not physically verified.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Alerts / reviews / settings

- Purpose: Alerts / reviews / settings.
- Implementation: `Views/TradeIntelligenceCenterView.swift; Views/TradeReviewCard.swift; Views/Settings/AboutView.swift; ContentView.swift`.
- Visible route: Notifications → guarded workspace; trade review and settings routes need full per-role walk.
- Required entitlement: Owner/capability checks; alert navigation cannot authorize order.
- Backend dependencies: `trade_alerts.py; trade_review.py; profit_protection.py`.
- Database/storage: logged_trades; profit_protection_events; review/user state.
- Memory, initialization and cleanup: Notification navigation store; runtime tasks must clear on logout.
- Implementation / physical status: Source present; complete visible-route coverage UNVERIFIED.
- Outstanding requirements: corresponding regression register entries; resource costs below are measured by shared component, not fabricated per-screen attribution.

## Complete source inventory and remaining trace work

Each view below is inventoried, not automatically a separate product feature. Supporting cards/sheets inherit their parent route and authorization; unclassified routes remain UNVERIFIED. `referenced` means lexical occurrence only, not proven reachability.

| iOS view file | Git state | External lexical references | Physical status |
|---|---|---:|---|
| `ChaseINGreen/Views/Adaptive/WorkspaceCardLayout.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdminAutoTraderView.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdminBrokerActivityView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdminEpisodeReplayView.swift` | UNTRACKED | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdminHomeView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdminPendingActionsView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdminShadowViewer.swift` | UNTRACKED | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdminTraderCockpit.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdminTradingLabView.swift` | UNTRACKED | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdminUserDetailView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AdvancedAdminOperationsView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AppUnavailableView.swift` | tracked (may be modified) | 11 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/AquaAPIIntakeView.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/AIInsightsPanel.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/AccountOrganizationSheet.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/AccountSidebar.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/AquaTradeActivityPanel.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/BatCaveView.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/BrokerDiagnosticsPanel.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/BrokerManagementPanel.swift` | tracked (may be modified) | 3 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/BrokerRoomView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/BrokerTradingSurface.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/ExecutionPanel.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/KrakenDraftPrivacyShield.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/NormalizedPositionCard.swift` | tracked (may be modified) | 3 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/OpenPositionsPanel.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/PortfolioSummaryPanel.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/TickerExecutionPlanView.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BatCave/WorkstationInstrumentBrowser.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BrokerAccountManualSyncSheet.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/BrokerAccountsView.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/CandleChartView.swift` | tracked (may be modified) | 4 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/CandleCloseCountdownView.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/DashboardView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/EpisodeTradingChart.swift` | UNTRACKED | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/MLInsightsCard.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/MLLearningLabView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/ManualExitConfirmationSheet.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/MarketDetailView.swift` | tracked (may be modified) | 8 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/MarketIntelligenceExplanationButton.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/NewTradeView.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/OpportunityScreenerView.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/PreTradeContextCard.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/QuoteSourceWorkspaceCard.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/RecordedDecisionTimeline.swift` | UNTRACKED | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/RobinhoodConfirmTradeView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/RobinhoodConnectionView.swift` | tracked (may be modified) | 3 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/Settings/AboutView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/SplashScreenView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/SubscriptionPaywallView.swift` | tracked (may be modified) | 4 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeActionPanel.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeActionPrompt.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeActionRow.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeActionSheet.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeCardView.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeDashboardView.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeDetailView.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeIntelligenceCenterView.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeLogViewModel.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeOpportunityCard.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradeReviewCard.swift` | tracked (may be modified) | 0 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TraderOSWorkspaceCard.swift` | tracked (may be modified) | 1 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradingCalendarView.swift` | tracked (may be modified) | 6 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/TradingWorkspaceView.swift` | tracked (may be modified) | 5 | NOT ACCEPTED by this audit |
| `ChaseINGreen/Views/WatchlistView.swift` | tracked (may be modified) | 2 | NOT ACCEPTED by this audit |

Backend route modules (all require individual dependency review before claiming full authorization coverage):

`account_capabilities.py`, `account_recommendations.py`, `account_workspace.py`, `admin_dashboard.py`, `admin_operations.py`, `admin_users.py`, `broker_accounts.py`, `broker_connections.py`, `broker_portfolio.py`, `broker_workspace.py`, `crypto_brokers.py`, `debug.py`, `execution.py`, `ibkr.py`, `market_data.py`, `match_trader.py`, `match_trader_auth.py`, `match_trader_readonly.py`, `me.py`, `ml_insights.py`, `ml_observer.py`, `ml_outcome.py`, `ml_pipeline.py`, `opportunity_screener.py`, `position_management.py`, `position_size.py`, `pre_trade.py`, `profit_protection.py`, `prop_firm_rules.py`, `quotes.py`, `robinhood_execution.py`, `robinhood_readonly.py`, `setups.py`, `trade_alerts.py`, `trade_approval.py`, `trade_intent.py`, `trade_journal.py`, `trade_opportunities.py`, `trade_review.py`, `trade_stats.py`, `trade_tools.py`, `trader_os.py`, `trades.py`, `trading_ai.py`, `trading_calendar.py`, `unified_portfolio.py`, `watchlists.py`

## Remediation update — 2026-11-29

See [bounded remediation report](docs/remediation-20261129/RESULT.md). Existing Admin decision replay recovered with explicit Broker Room navigation; paused replay timer removed; session-generation response guard added; short-landscape room now scrolls. All physical statuses remain OPEN/PENDING, including R01/R02. Gold real-trade playback and exact My System equivalence remain blocked by missing verified implementation, not silently substituted. Resource fixes preserve existing Razer route, last-good data and owner authorization. No deployment/install.

## Permanent product requirement — complete manual broker execution

**Manual execution is a first-class product requirement, not an Auto Trader or emergency-only feature.** Preserve discoverable account-scoped order entry, sizing, market/pending orders, SL/TP, amend/cancel, break-even, provider-supported trailing and partial/full closure through every layout change. Selecting a provider/account/instrument never authorizes execution. Manual trading must not require ML, Observer, Auto Trader, Copy Trader or Razer.

Provider support, account eligibility, product scope and live qualification are separate. [Capability matrix](docs/manual-execution-20261129/PROVIDER_CAPABILITY_MATRIX.md) records Aqua, IBKR, Kraken, Coinbase, Webull, Fidelity, Robinhood Crypto, Crypto.com and Trade The Pool. Do not present absent/unverified adapters as working.

Local recovery: [implementation](docs/manual-execution-20261129/IMPLEMENTATION.md). Existing Broker Room → selected Aqua account → **Manage live positions & pending orders** (Admin only); selected instrument → **Order entry, sizing & pending amendment — preview** (Admin qualification mode). Existing Confirm Trade preserved. Backend `match_trader_manual.py` / `manual_management.py`, shared intent/transport/readback; iOS existing AquaMarketEntrySheet and new manual-management surface. Store compact material intents/readbacks in existing execution/truth tables; no research/ML dependency. No background worker; explicit reads only, bounded transport, UI cancellation/session isolation. Runtime activation and account capabilities default unavailable. Physical acceptance OPEN; native trailing and generic live entry/amend NOT QUALIFIED. Future work must update this record and cannot silently remove the complete lifecycle.

## Manual scaling and Copy Trader — local qualification 2026-11-29
Permanent requirement: complete account-scoped manual execution includes adding and reducing exposure, protection and sizing; emergency management is a subset. Copy Trader supports distinct Direct/Intelligent semantics, exact master/follower routing and independent follower protection. Neither source existence nor mocked qualification establishes live readiness.
- Backend: `manual_management.py`, `manual_account_risk.py`, `copy_qualification.py`, existing execution intent ledger/transport/readback. No separate sender or worker. New-entry server assessment is fail-closed; no client-supplied economics/authority.
- UI: Broker Room selected-instrument Add Exposure ticket; existing-position Manage Protection / Reduce Exposure; destinations → Copy Trader qualification. Admin-only local qualification, existing server ownership/authorization retained. No new Gold rights.
- Storage/lifecycle: existing bounded material execution intents only; copy qualification claims reuse unique keys; no raw research, queue, polling or Razer dependency. UI tasks cancel/invalidate with session/background changes; copy setup is local ephemeral state without API calls.
- Tests and open blockers: [local qualification](docs/manual-execution-20261129/LOCAL_QUALIFICATION.md). Entry/amend and live copy lifecycle remain unqualified/disabled. Physical acceptance OPEN; Gold real-trade Playback unresolved.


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

### Broker Room account-selection runtime repair — 2026-11-29
BrokerRoomView.swift retains its carousel and account-scoped Positions / Orders / History controls. Concrete SwiftUI body boundaries defer destination construction beyond the parent room's Debug stack; no additional worker, cache, database storage or execution permission. Physical account selection passed after two captured stack-guard crash reports and one failed row-only attempt. Original editor and repeated navigation acceptance remain open. See REGRESSION_REGISTER account-selection entry.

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


## Existing Quick Trade: account-scoped manual sizing and recovery — 2026-11-29
Implementation: TradeEntrySheet → existing AquaMarketEntrySheet, APIService+ManualManagement, ManualPositionManagement models. Admin-only official execution; Buy/Sell selection is not submission. Calculate Size uses server evidence; exact Review and confirmation are separately gated. Existing intent ledger supplies unresolved-order recovery; ambiguous outcomes never automatically retry. Sizing keeps only transient UI results, no background worker/cache. Existing Analyze Trade/historical protection and account synchronization preserved. Six focused model/authorization tests and canonical iPhone Debug build pass. New changes not installed or physically accepted; live entry/copy/Auto Trader remain disabled and incomplete pending provider/risk qualification.


## Copy Trader discoverability correction — 2026-11-29
BrokerRoomView now exposes the existing CopyTraderQualificationView as a visible bordered bottom-toolbar navigation control, under the unchanged non-banned Admin policy. Other destinations use a labeled Tools menu. No new screen, account enrollment, copying authority or execution call. Account roster remains dynamic/owner-scoped; prospective accounts are not hardcoded. Recovered exact-position editor route unchanged. Canonical Debug build and six focused authorization/model tests pass; physical acceptance pending authorized in-place installation.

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

## New Trade and copy entry integration — November 29, 2026
NewTradeButton routes Trade Home, selected Aqua Broker Room and MarketDetailView to the existing AquaMarketEntrySheet. Exact account/instrument carry through; missing context requires explicit selection. Admin manual entitlement unchanged; account selection never grants execution. Existing Copy Trader provides a master New Trade route. CopyEntryReviewSection loads the existing owner-scoped inactive draft, checks connection/roster identity, allows explicit participation and fixed/proportional quantity preferences, and uses shared server sizing/risk previews. This is not server enrollment or live copying. Selection blocks accidental master-only submission. No timers or new persistence; cancel/invalidate on edits, background and disappearance. Tests/build are engineering evidence; physical navigation acceptance OPEN. Missing account economics/program terms and copy lifecycle/recovery qualification remain blockers, not claimed provider lack of market-order support.


### November 30 — existing ticket follower preferences and grant lifecycle
Implementation: Views/BatCave/CopyEntryReviewSection.swift, ManualPositionManagementView.swift, Models/ManualBatchClose.swift. Navigation unchanged: Broker Room/account → New Trade or Manage live positions & pending orders. Existing Admin/manual capability and owner/account/connection checks apply. Per-follower drafts are transient memory; no credentials or execution authority persisted. Saved inactive configuration remains distinct from server enrollment. Background/disappear cancels reviews; owner/master/account changes invalidate results. Foreground reads stored manual authorization without regranting or broker polling.
Backend dependencies remain manual authorization/status and existing account-specific ticket/risk review; existing intent/truth ledger, no new database or worker. Tests:14 Swift plus canonical iPhone Debug build. Physical acceptance OPEN; copying inactive and no operational claim. Independent follower inputs are implemented locally, not a verified live copied lifecycle.


## November 30 — coordinated account lifecycle and request admission repair
Existing Broker Room, Copy Trader and New Trade reuse the authoritative account roster and lifecycle revision; reconnect preserves UUID without inheriting revoked grants. Exact account/owner guards remain server-side. Background reads are bounded; explicit read verification is coalesced and cannot imply execution. No new screen, worker, research destination or migration. Implementation, limitations and evidence: ACCOUNT_LIFECYCLE_INTEGRATION_20261130.md (iOS docs / backend docs/manual-execution-20261129). Backend 248 passed + isolated PostgreSQL 90; Swift 54; canonical iPhone Debug built. NOT deployed/installed or physically accepted. Partial-close session evidence, full copy dispatch/pending-fill recovery and account economics remain open.


## Physical account-data PASS — 2026-11-30 07:16:01 EST
Owner verified317960 balance9900.69/equity9901.95/free5457.55/unrealized1.26 and individual position cards/Manage buttons on ee112ec with e38f541. Production closed history reconciles four new exact-position closures totaling-92.02; today's recorded net-75.72. Existing account permission remains valid;05:01 screenshot is historical only. Three new0.05 positions retained independently. Manage editor and execution acceptance remain OPEN; no partial fill inferred from counts. Full evidence: backend docs/manual-execution-20261129/RELEASE_E38F541_EE112EC.md.


## Manage-after-Sync admission correction — November 30
Production07:16:03 Sync returned200;07:16:18 and07:16:22 management/context returned409 while authorization/status returned200. Reproduced local cause: owner Sync spends five reads; default passive context permits at most four total rolling reads and is denied. Explicit editor open/Verify now passes interactive=true through the existing endpoint. Timed historical-editor refresh defaults false; no polling or limits increased. Shared bounded context cache still suppresses duplicate reads; current grants are rechecked and execution confirmation/reconciliation remain independent. 85 backend regressions and canonical iPhone build passed. NOT yet deployed/installed/physically accepted. This fixes editor admission after Sync, not the separate whole-sequence twenty-read contention limit. No grants/gates/broker changes.


## OPS-20261201 — Owner physical reliability failures

All owner-reported failures remain open: rejected partial-close false unresolved state; selected-account adaptive sync and capacity; Aqua Analyze rate limit; Kraken Purse stale; Kraken Business missing fields/isolation; Robinhood Sync/holdings and wrong broker text; IBKR timestamps; indicator/timeframe crashes; complete manual lifecycle/economics; Copy Trader lifecycle/mapping; RSS attribution; staged portfolio capacity; twelve-step physical acceptance. No build or synthetic test closes physical acceptance. See docs/operational-reliability-20261201/REGISTER.md and OWNER_REQUIREMENTS.md for individual requirements, evidence and affected components. No deployment, installation or live execution authorized.

Final staged1/2/5synthetic results and unresolved physical/provider gates: [operational summary](docs/operational-reliability-20261201/SUMMARY.md). No deployment or installation; physical acceptance OPEN.

### December 1 07:39 physical evidence correction

Broker Room foreground snapshots and XAUUSD MarketDetail: physical FAIL, recovery pending. Existing controls/components retained. Scoped admission accounting, visible refresh eligibility, explicit unavailable chart/analysis and adaptive badges under local qualification; no new worker or account enrollment. Full-account refresh remains bounded at 90 seconds and is not continuous exposure monitoring. See docs/operational-reliability-20261201/PHYSICAL_FAILURE_0739.md. Crash acceptance remains OPEN.

### Compatible reliability qualification (December 1)
Explicit market-evidence response contract and one bounded foreground chart recovery prepared. Physical acceptance FAILED/OPEN. Long-run Sync starvation and cold multi-timeframe admission remain blocking; see COMPATIBLE_RELEASE.md. No execution or automation policy change.

## Aqua execution receipt correction — December 2

Existing New Trade and Manage Position display safe broker rejection and exact pending/fill readback status. No replacement screen or worker. Legacy decoding retained; entry-price break-even explicitly excludes costs. [Qualification](docs/aqua-execution-completion-20261202/IOS.md). Physical/live acceptance OPEN; not installed.


## December 2 owner-manual ticket release
Existing New Trade and Aqua manager retain exact account scope and explicit transaction confirmation. Owner fixed quantity is independent of automatic sizing/economics; missing estimates remain unavailable. Combined SL/TP permission composition repaired. Existing chart provides the existing manager over the chart, not another workspace. One coalesced normal history Sync follows verified broker result. 14 Swift tests and signed Debug build passed; physical acceptance OPEN. See docs/aqua-execution-completion-20261202/IOS.md. No automation activation.


## December 2 fast manual ticket correction — physical acceptance FAILED/OPEN

Preserves the existing Aqua ticket/editor. Adds the existing candle chart with draft SL/TP overlays, owner-chosen price tolerance shortcuts, broker-step quantity/price controls, keyboard Done, collapsed advanced sizing, exact-ticket durable recovery and account-scoped quote caching. Same-direction protection remains within the selected account. No polling timer, automatic submission, grant change or automation activation.

Temporary inactive transitions preserve reviewed drafts. Actual backgrounding dismisses confirmation without deleting fields. The manual-entry host no longer drops master selection on a failed informational roster read; verified lifecycle invalidation still applies. These source-level reset paths are corrected; the exact historical screenshot transition is unproven. No December 2 app crash was present in available device crash logs.

65 focused Swift tests passed. The physical-iPhone Debug compile passed. New source is not installed. Expired final confirmation now produces an explicit message instead of returning silently. Native trailing, verified dollar-profit inversion where economics are absent, protection-line dragging, sustained on-device latency and actual execution remain unqualified. Visual chart lines are drafts, never proof of broker protection. Quote freshness ages from original provider timestamps; retained candles show their actual loaded timeframe.

Backend must be deployed first for /tickets/{intent_id}/status. A timed-out intent is never resent: the server must establish that it was unclaimed and its confirmation deadline expired before a new review is permitted. Owner approval is required for release and owner confirmation for every trade.

## December 3 Aqua manual ticket recovery — physical acceptance OPEN

`AquaTradeActivityPanel.swift` remains the existing ticket/editor. Single-account manual entry no longer loads inactive Copy Trader follower configuration. Broker specification initialization, decimal numeric controls, pending-price validation, optional protection and expandable risk/tolerance detail retained. `AquaAPIIntakeView.swift` no longer mislabels read-only intake as the manual execution gate. No new screen/worker/storage. 36 focused tests and iPhone Debug build passed; current installed f273186 failed and replacement has NOT been installed. Live acceptance remains required.

## December 9 — Manual trading platform integration
Release branch lacked nine existing Aqua/reliability commits. Integrated on a separate branch as c6afc3d, preserving public subscription/access policies and original dirty worktrees. Native macOS UIKit/input/navigation build blockers repaired; desktop sandbox outgoing-network entitlement added. iOS/iPadOS and signed native macOS builds pass;214 backend tests and104 Swift tests pass. Native login shell opens; authenticated desktop session and broker-confirmed owner lifecycle acceptance remain OPEN/NO-GO. Auth0 macOS logout allowlist and missing Apple server notifications are separately documented approval/qualification items, not silently changed. See docs/manual-platform-qualification-20261209/RESULTS.md. No deployment, Apple release, grant change or broker submission.


## 2026-12-10 — Admin customer intelligence and desktop continuation
Existing Admin Users/detail routes now expose optional subscription provenance and observed client metadata, separate administrative access confirmation/history, source filters and responsive native table columns. Unknown evidence is unavailable; no Sandbox/admin revenue classification. Local backend contract extension is undeployed. See `docs/desktop-subscription-20261210/STATUS.md` for tests, native observations and remaining identity/Apple-state gaps. Desktop chart uses existing engine; precise source candle inspection observed, complete resize/mobile acceptance remains open. No entitlement or execution authority changed.
