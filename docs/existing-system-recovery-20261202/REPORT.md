# Existing-system recovery — December 2, 2026

**Decision: local recovery integration only; NOT operationally accepted and NOT authorized for deployment.** No production reads/writes, broker calls, notification delivery, installation, grants or automation activation were performed in this recovery pass. Device app inventory was read-only. “Active” below means an inspected call path, not a live production success claim.

## Provenance and preservation

Backend branch `repair/existing-system-recovery-20261202` starts at IBKR recovery `e9b9411c4509b69b0b444ea6bd35c2df3d79769b`; iOS branch of the same name starts at `e2a485dc18eff616419b68768309e3590f922c6e`. These retain the reliability baseline and IBKR repair. Canonical dirty checkouts were not edited. No wholesale revert, candidate merge or branch switch in those checkouts occurred.

`CANDIDATE_COMPARISON.json` records exact production/reference, reliability, IBKR and latest directional source hashes and ancestry. Production reference is `c51f06d9066bf1ceb129e1d334f080919c7f6c2c`; it was NOT re-queried live in this pass. Reliability is `a4e49a48a2fad377f14125a24e58583ec54e5937`; latest directional `d10fe5a0b8ad428ad68dd863a822b64670ca7e5e` and iOS `e37f0861f1c0616fa8b39f5ab4bc30fc3c67f7b8` remain separate. We did not adopt their new directional classification as proof of historical recovery.

Connected iPhone 11 Pro Max and iPhone 15 Pro each report com.APLDEVO.ChaseINGreen **1.1 (15)**. Reused build numbers do not identify source revisions. Neither was updated, launched for testing, or changed. Older-reference SHA and backend pairing remain unknown; their on-device About/provenance screen or retained signed artifact is needed. An old client may still use the current server.

## Confirmed regressions and local repairs

| Finding | Historical evidence | Local correction | Limit |
|---|---|---|---|
| Canonical account alerts lose historical MACD interpretation | `87994f1c461c52d1463cff13eb01c4df6ad7d851` sets `df=None` for broker scope, commenting that canonical candles replace Yahoo; consumer never reads attached values | Existing canonical closed-candle producer reuses `_calculate_macd_from_df`; historical `build_technical_context` consumes qualified M15 state/histogram and original weighting | Not a new directional algorithm; no session VWAP invented; stale/provisional evidence rejected |
| Manual Pre-Trade refresh loses selected account | Dashboard `loadPreTradeContext` sends `broker:nil, accountKey:nil`; scoped helper already exists. History includes `2441ef3`, `9acb351`, `955ee52` and later `054451a`; see source rather than attributing every behavior to one commit | Visible manual refresh calls existing scoped helper, retaining generation fence | General unscoped analysis remains available |
| Aqua analytical requests can send GC=F while owner selects XAUUSD | WatchSymbol deliberately separates public `requestSymbol=GC=F` from `tradeSymbol=XAUUSD`; broker path reused public symbol | Account-bound Aqua paths send native symbol/provider instrument; request deduplication includes account, connection, provider and instrument | Server still verifies native universe; no futures executable-price substitution; public analysis remains a proxy path |
| Multiple positions described as flat | `BrokerContext.position` intentionally returns only a unique position; `guidance` mistakes absence of a unique position for absence of exposure. Present from `87994f1` | Explicit multiple-position guidance; no arbitrary position or fabricated aggregate P/L | Financial totals still require accepted valuation |
| Robinhood quote unrelated to held BTC | `6ccbf0a` introduces first tradable product selection `[:1]` | Existing single quote request selects held USD pairs, deduplicated and capped at existing 20-pair client bound | Missing pairs/quotes remain unavailable; no new polling; holdings are not derivative positions |
| Late foreground alert response can cross logout/session change | Existing loop delivers after await without session-generation fence | Recheck generation/cancellation before each account evaluation and before delivery | Does not create continuous background monitoring or APNs |

## Original intelligence: what was recovered, what was not

History collected across all local refs is retained in `HISTORICAL_DIRECTIONAL.txt` and `HISTORICAL_ALERTS.txt`.

- `e49a57d` introduces historical MACD/VWAP alert context. EMA12/26, signal9 and current-versus-previous histogram are retained; bullish/bearish weights remain ±12 with ±5 momentum adjustment. Synthetic identical closed inputs now reach this original consumer without another Yahoo fetch.
- `10b1229` improves historical MTF direction sensitivity; `8731cc2` adds higher-frame confirmation; `2b1d00db` gates raw score by MTF entry confirmation. Older voting combined text/pressure/momentum/latest change that could derive from the **same candle**. Blind restoration would count one observation several times; it was not done.
- `87994f1` introduces frame authority and mechanics. Canonical `_features` retains latest-close-change compatibility at ±0.15%; separately calculated path structure feeds `frame_vector`. RSI, EMA9/20/50/200 and MACD use warmed closed windows. This pass preserves that separation.
- `7032aaa` adds summary agreement/freshness/session conditions which can reduce the summary to WAIT; downstream presentation can label that sideways. A restrictive summary is not proof the higher-frame analysis never ran. The original owner-preferred end-to-end version has **not yet been uniquely identified** from physical reference builds.
- Existing `TraderContextService` already passes `(owner, account, broker, symbol)` into bounded `VECTOR_HISTORY` (128 scopes, 32 vectors). It is not disconnected. General requests lacking a full scope do not gain durable thesis history; process restart clears this runtime history. `observe_thesis_shadow` is opt-in, not an always-on deployed ML monitor.
- `technical_indicator_service` calls a MACD-above-signal relationship “bullish_cross”; this alone does not prove a newly timestamped crossover. We did not relabel it as verified historical crossover detection.
- No authenticated pre-breakout XAUUSD closed-candle corpus was supplied or fetched. The described H4/H1/M15 bullish development and lower-frame breakout cannot be backtested from screenshots. It remains an explicit regression scenario, not an accuracy PASS.

### Timeframe and indicator coverage

Canonical frames: H4, H1, M30, M15, M5, M1. RSI and EMA/MACD are calculated per warmed frame; top-level quote indicator aliases come from M15. Mechanics reads per-frame path/structure/finality rather than treating each indicator alias as an independent vote. Original MACD histogram-change interpretation is now restored to the alert consumer. RSI slope and true crossover timing are not established by a single latest scalar. Bollinger/chart overlays exist separately from the server decision path; their display does not establish decision integration. Structural high/low and range analysis exist. ATR/VWAP remain dependent on actual input data; session VWAP requires session boundaries and appropriate volume. No tick-volume or multi-session substitute was introduced.

## Existing-system inventory and functional paths

Paths below are relative to backend `app/services/` unless prefixed `routers/` or iOS. The full source census in `SOURCE_INVENTORY.csv` includes additional services, models, routers and views, so the named families are not treated as exhaustive runtime proof. Prior registry details remain in FEATURE_REGISTRY.md. Unmentioned physical checks are OPEN, not passed. Shared authenticated APIs enforce owner/role checks; analysis does not authorize transactions.

| System | Actual path / dependencies | Status and missing link |
|---|---|---|
| Pre-Trade Context | iOS Dashboard → routers/pre_trade → broker_context_service → canonical_timeframe_service → trader_context_service/pre_trade_context_builder | Active request path; local account-routing fix; absent evidence stays unavailable; physical OPEN |
| Trade Opportunity | Dashboard → routers/trade_opportunities → shared context/MTF/features → response | Active; local native-symbol fix; agreement/calibration and historical accuracy unresolved |
| Direction arrows | candle path → multi_timeframe_analysis → summary → Dashboard/TradePathIntelligence | Implemented; summary can suppress context; owner-preferred historical version not uniquely identified |
| Multi-timeframe intelligence | canonical six frames → frame_vector → mechanics_assessment → context | Active; bounded scope history already wired; no pre-breakout historical validation |
| MACD/crossover | technical_indicator_service plus technical_indicators historical helper | Competing interpretations; original histogram consumer restored locally; relationship ≠ timed crossover |
| RSI/EMA momentum | canonical closed bars → indicators → market_intelligence_features/trader context | Executed with warmup, not proof of predictive quality |
| Trend continuation/reversal | candle_pattern_service, market_intelligence_features, MTF mechanics | Active context calculations; missing evidence must not become confidence; physical OPEN |
| Support/resistance | canonical structural extrema / market feature calculations → existing analysis | Calculated where valid bars exist; not independently broker-authoritative order levels |
| ATR/VWAP/Bollinger | chart overlays + technical_indicator_service | Partial end-to-end integration; no session VWAP manufactured; chart stability not physically reaccepted |
| Entry timing intelligence | MTF lower frames → entry_permission/context scenario | Present; unavailable lower frames remain explicit; not an execution grant |
| Position Size Engine | routers/position_size → position_size_engine; manual risk evidence → existing ticket | Implemented, evidence/operation-gated; no live qualification in this audit |
| Execution levels | context scenario/technical feature levels → existing analysis/ticket | Advisory versus executable distinction required; cannot certify unsupported broker stop distances |
| Alert evaluator | routers/trade_alerts → accepted valuation → trade_alert_engine → technical context/protection state | Active request path; repaired MACD input; paid monitoring and position evidence required |
| Legacy alert wrapper | trade_alert_service.TradeAlertService.process_alert | No active caller found in app source; not the registered route implementation |
| Legacy market monitor | core/trade_monitor.TradeMonitor | Implementation found, no constructor/runtime registration found; cannot claim operational continuous monitoring |
| Notification builder | trader_notification_service.build_notification | Data builder, no active caller/dispatcher found; not APNs |
| Local notifications | Dashboard evaluation → ChaseTradeNotifications → UNUserNotificationCenter | Real local scheduling exists; cooldown/batching; late-session delivery fenced locally; OS delivery not tested |
| Push/APNs | app notification delegates/categories | Permission and notification handling exist; no registerForRemoteNotifications/device-token backend found in searched source/history. Remote delivery NOT established |
| Opportunity monitoring | opportunity_screener_service startup + opportunity_activity/history; Dashboard opportunity notification | Existing screener and request views; no proven bridge from server opportunity event to remote notification |
| Watchlist monitoring | routers/watchlists + Dashboard selected symbol/refresh | Persistence/navigation exist; autonomous every-watchlist alert subscription not established |
| Profit giveback | accepted position P/L → profit_protection_state → LoggedTrade alert state → trade_alerts | Active request-time state; historical peak without quantity/incarnation history is not verified protection |
| Position protection monitoring | profit_protection_intelligence / trade_surveillance_service / live_trade_monitor | Report generation active in context/Trader OS; not evidence of an independent daemon or broker-side protection |
| Journal | normalized history → journal_service → routers/trade_journal → existing iOS Journal | Existing account-scoped path; prior owner Calendar/data PASS preserved; new live reconciliation not run |
| Calendar | recorded trades → trading_calendar_service/router → iOS Calendar | Existing history path retained; full cross-account physical acceptance remains distinct |
| Trade coaching | trader_coach_service via context/Trader OS | Implemented advisory path; not equivalent to notification dispatch |
| Decision Replay | episode_replay and existing AdminEpisodeReplayView | Existing bounded recorded/research episode route; no claim of Gold real-trade Playback completion |
| Real-trade Playback | recorded history and existing chart/replay references in registry | Still incomplete physical acceptance; candle/entry/exit evidence and visible route must be checked separately |
| Trader OS | routers/trader_os → trader_os_engine → context/live monitor/public mapper | Active report API; data/entitlement and stale-state dependent |
| Account Command Center | existing account summaries/Broker Room and Admin operational views | Source/navigation family present; not a separately verified complete runtime system |
| Broker Room | Dashboard → BrokerRoomView → broker surface/account selection | Existing carousel preserved; exact account routing retained; no new workspace |
| Manual trade management | original AquaTradeActivityPanel/editor + manual_management/authorization/batch | Existing route, durable safety checks retained; no broker mutation or execution acceptance performed |
| Copy Trader | Broker Room → CopyTraderQualificationView → shared execution/copy qualification | Visible route exists; dispatch/mapping qualification remains separate; OFF, not certified operational |
| Auto Trader | AdminAutoTraderView + existing execution/system controls | Restricted/configuration-dependent; OFF; no new activation or worker |
| ML observation/training | ml_event_service, ml_market_observer, ml_training_pipeline/dataset | Enrollment/role/source-dependent; broker activity alone does not imply training capture; not enabled |
| Research archival | research_archive/local ledger/working set and Razer policy | Existing bounded architecture retained; no archive duplication, Razer contact or research enrollment |
| Background workers | main lifespan: Kraken streams, product recording, screener, broker_observation_runtime, telemetry | Registered start/stop paths exist; env enrollment/config still determines activity; no worker added |
| Authentication/subscriptions | existing auth/session capability policy, /me, subscription services | Existing implementation preserved; no permissions/pricing changes; untested live here |
| Discovery | existing screener routes and iOS entitlement policies | Free restriction preserved; Gold/internal access tests separate from useful market evidence |
| Product analytics | existing product_intelligence recording | Existing startup owner; no extra telemetry or data collection added |
| My System/People/Research & Learning | existing registered admin/research views and registry routes | Source/navigation evidence retained; comprehensive device/role reachability still OPEN |

## Alert recovery boundary and ownership

Actual active path is foreground Dashboard → paid authenticated `/trade-alerts` → accepted exact-position valuation → engine + persisted protection state → API response → local notification cooldown/batching → OS notification center. Local notification permissions and device settings can prevent delivery. Source does not establish continuous surveillance while the app is suspended. `TraderNotificationService`, `TradeAlertService` and old `TradeMonitor` are not interchangeable with this path.

No APNs sender/device registration was found in searched app sources or `git log --all -S registerForRemoteNotifications` (iOS) / APNs source search (backend). This is a bounded evidence statement, not proof nothing ever existed outside tracked repositories. Restoring a missing remote implementation requires locating the original service/configuration; introducing a new sender would exceed “recover first.” No customer test notification was sent.

Known remaining local dispatcher issues: fingerprint is stored but not compared; cooldown timestamp is set before notification-center scheduling succeeds; batch state is process-local. These are documented rather than calling delivery fully qualified. Background capability, permission-denied UX and notification action owner binding require a controlled device test and original deployment artifacts. Starting old yfinance TradeMonitor alongside existing workers would create duplicate polling; it was not done.

## Broker recovery status

- **IBKR:** preserved prior recovery commits and tests, including source timestamps, bounded read cancellation and truthful unavailable states. Personal/Company workers unchanged. No current authenticated Gateway read made; prior expiry evidence is not current proof. History ingestion configuration unchanged.
- **Robinhood:** official Crypto connection → owner-bound account roster → core holdings/buying power → optional orders/pairs/quotes → BrokerTruthEvent snapshot and existing `persist_observation`. Core truth survives optional read failure. Read-only truth endpoint returns retained data; refresh endpoint performs provider requests. Live credential/endpoint state wasn't queried, so stale retained data cannot be called fixed operationally. This pass corrects unrelated product quoting. Crypto API is not equity/options coverage; buying power is not cash and asset quantity is not P/L.
- **Kraken:** native account/connection and crypto ingestion paths preserved; no public BTC price used as proof of private account P/L. Purse/Business physical failures require existing exact-connection Sync and timestamp validation after approved release.
- **Aqua:** official adapter/read coalescing and durable manual execution boundaries retained; no legacy session fallback restored. Analytical instrument and account context corrected locally. Related positions do not become one fabricated position.
- **Other brokers:** provider capability surfaces and historical registry remain; no blanket operational claim from a connection row. Unsupported/unverified integrations require official capability and authenticated runtime evidence, not synthetic success.

## Qualification and evidence

All Python runs used a clean subprocess environment, dotenv disabled, in-memory SQLite and synthetic provider responses. No credentials or production database were loaded. This is integration/source qualification, not production/PostgreSQL/physical acceptance.

Baseline tests reproduced three failures on untouched e9b9411: two stale alert fixtures lack current entitlement/valuation contract, and Aqua display adapter fixture lacks `observe`. Negative log preserved. Fixtures now assert current fail-closed missing-observation behavior (409, no alert state commit) and implement the current display interface; production authorization was not weakened.

Final results and exact commits are recorded in QUALIFICATION.md. Full source-wiring tests are explicitly static guards, not runtime navigation claims. Tests verify historical closed-candle MACD weighting, stale/provisional rejection, no public fallback, multi-position guidance, held-asset Robinhood quote routing and existing broker isolation. Existing Swift suite and iOS Debug build run without installing.

## Required next physical acceptance (separate release approval first)

1. Preserve both reference phones; record About/version and known old app behavior before any update. Establish binary/source provenance if artifacts exist.
2. Select exact Aqua account and XAUUSD; automatic and manual Pre-Trade refresh plus Trade Opportunity must retain native XAUUSD, account and provider. General Gold analysis must label GC=F as its distinct proxy, never broker price.
3. Review H4/H1/M15/M5/M1 evidence and timestamps on a known recorded candle set; distinguish relationship, new crossover, higher-frame structure and entry readiness. Owner identifies whether this reproduces the historical useful behavior.
4. Controlled alert generation/OS delivery on an approved test device, including denied permission, cooldown, batch, logout and backgrounding. No automatic customer notification testing. Continuous background alert acceptance stays OPEN until original server/registration path is established.
5. Robinhood exact Crypto Sync: verify BTC quantity, USD pair quote source/time, buying-power label, optional endpoint failures; no claim of unavailable cost-basis P/L. Kraken each connection; IBKR Personal/Company source timestamps separately.
6. Recheck two same-account positions: neither reported flat, no cross-account values. Check Journal/Calendar and existing management navigation without submitting.

Owner decisions/evidence still needed: identify/reference the remembered old build and its backend; supply verified pre-breakout candle recording if retrospective accuracy is required; approve any later test installation/deployment; locate original APNs/server artifacts before treating missing remote dispatch as a recoverable deployed system. No grant, order or automation decision is required for this local recovery work.
