# Complete manual broker execution: permanent recovery inventory

November 29, 2026. Emergency management is a subset, not a substitute for full manual execution. No provider is enabled by this matrix. Source presence is not live qualification. Account permissions and product/region limitations always apply.

Legend: **I** existing/local implementation; **S** documented provider support; **R** restricted/gated; **U** unverified; **N** not implemented in inspected Chase integration. N does not assert that the broker globally lacks the capability.

| Provider | Market / pending | Sizing | SL / TP | Amend / cancel | Break-even / trailing | Partial / full reduction | Chase status |
|---|---|---|---|---|---|---|---|
| Aqua official Trader API | I/S/R market, limit, stop ticket contracts | I minimum/step/precision; dollar risk/margin U for generic accounts | I/S/R separate SL/TP PATCH | I/S/R amend preview, cancel management | I/R entry-price stop; trailing U/disabled | I/S/R exact position close contract | Account-scoped local manual management and entry/amend preview; no live activation. Old first-acceptance entry remains separately scoped. |
| IBKR | I preview models; S venue order APIs; Chase sender N | I readiness checks; live buying-power/risk U | S order types, Chase lifecycle U | S provider; Chase lifecycle U | S provider trailing order types; Chase U | S opposite-side/position-specific trade semantics; Chase U | Read-only client, order previews and readiness; no qualified complete manual sender recovered. |
| Kraken spot | I market/limit/stop/TP preview, add-order client; S/R | I exact Decimal/pair constraints and available balance | I/S preview contract; linked protection lifecycle U | I client amend/cancel, S/R | S provider trailing; Chase qualification U | I sell quantity semantics, R funds/fees; not a leveraged position close | Existing feature flag and API permissions preserved; full position-management/UI qualification remains open. |
| Coinbase | N sender; S Advanced Trade market/limit/stop-limit | U account economics; balance reads I | S bracket/stop configurations; Chase N | S provider edit/cancel; Chase N | U | Spot sale differs from derivatives close; Chase N | Current client reads accounts/order history, not full execution. |
| Webull | N Chase sender; S provider place API | U Chase | S product-specific orders; Chase N | S/R provider API-origin restrictions; Chase N | S product-specific trailing; Chase N | U Chase | Broker metadata/permission lane is not an adapter. No replacement built. |
| Fidelity | U authorized retail API; N Chase sender | U | U | U | U | U | No verified official execution contract for this integration. Do not use credential scraping or claim globally unsupported. |
| Robinhood Crypto | I market/limit submission; S/R Crypto scope | I exact quantity/estimated-price/account checks | R unavailable in current Chase contract | U provider cancellation in this review; N current sender cancellation | U/R | I sell quantity constrained to holdings; not short exposure | Existing supervised-v2 first-live authorization, user confirmation and reconciliation preserved. Equities excluded. |
| Crypto.com | N Chase execution; S Exchange create/cancel API | U Chase | U account/product-specific | S provider cancel; Chase N | U | U Chase | Existing balance/open-order/ticker reads; Exchange is not interchangeable with retail app access. |
| Trade The Pool | N Chase adapter; U provider contract | I rule/size context only | U | U | U | U | Prop-firm metadata is not trading permission; must not route through Aqua. |

## Recovered source locations

Backend:
- Aqua: `app/services/match_trader/trader_api_execution_contract.py`, `supervised_transport.py`, `management_bridge.py`, `manual_management.py`, `match_trader_execution_service.py`; `app/routers/match_trader.py`, `match_trader_manual.py`.
- Shared intent/order/fill/protection store: `app/models/broker_execution.py`; `app/services/broker_execution_service.py`.
- IBKR: `app/services/ibkr/orders.py`, `execution_readiness.py`, `client.py` (read-only orders/executions).
- Kraken: `app/services/crypto/kraken_client.py` (`add_order`, `amend_order`, `cancel_order`); `kraken_execution_preview_service.py`, `kraken_execution_capability_service.py`.
- Robinhood: `app/services/crypto/robinhood_execution.py`, `app/routers/robinhood_execution.py`.
- Coinbase/Crypto.com: `app/services/crypto/coinbase_client.py`, `crypto_com_client.py`; reads are not qualified mutation adapters. Existing error-to-empty handling is a separate qualification concern, not proof of empty holdings/orders.
- Other lanes: `account_capability_service.py`, `broker_permission_service.py`, `prop_firm_rule_service.py`; labels/rules cannot grant provider capabilities.

Canonical iOS:
- `Views/BatCave/AquaTradeActivityPanel.swift`: existing market-entry sheet recovered with separate official preview mode; legacy flow preserved, not routed into official credentials.
- `Views/BatCave/BrokerRoomView.swift`, `BrokerTradingSurface.swift`: same carousel/account surfaces; explicit manual management and ticket controls.
- `Views/BatCave/ManualPositionManagementView.swift`: account-scoped six-action management with confirmations/readback, disabled until qualified server grants.
- `Views/RobinhoodConfirmTradeView.swift`: existing Confirm Trade retained.
- `Views/TradeActionPanel.swift`: recorded-trade edits must not be confused with broker execution; no routing from these labels grants live authority.
- `ExecutionPanel.swift` / `TickerExecutionPlanView.swift`: existing recommendation/preview interfaces, not independent execution proof. New manual official ticket bypasses their ML dependencies.

## Provider primary references reviewed

- [MatchTrader positions](https://app.theneo.io/match-trade/trader-api/positions/update-position), [close](https://app.theneo.io/match-trade/trader-api/positions/close-position), [pending amendment](https://app.theneo.io/match-trade/trader-api/pending-orders/update-pending-order). Omitted protection fields remain unchanged; native trailing remains unverified.
- [IBKR order types](https://www.interactivebrokers.com/campus/?p=195739&post_type=ibkr-api-page), [modify](https://www.interactivebrokers.com/docs/web-api/v1/endpoints/orders/modify-order), [cancel](https://www.interactivebrokers.com/docs/web-api/trading/orders/canceling-orders). Cancellation receipt is not final cancellation evidence.
- [Kraken add order](https://docs.kraken.com/api-reference/trading/add-order). Supported order types do not qualify this account's complete lifecycle.
- [Coinbase create order](https://docs.cdp.coinbase.com/api-reference/advanced-trade-api/rest-api/orders/create-order). Product/account eligibility remains separate.
- [Webull trading](https://developer.webull.com/apis/docs/reference/trading/), [stocks](https://developer.webull.com/apis/docs/trade-api/stock/). Replace/cancel restrictions include API-origin and product limitations.
- [Crypto.com Exchange](https://exchange-developer.crypto.com/exchange/v1/docs/api/rest-single-page/).
- [Robinhood Crypto documentation](https://docs.robinhood.com/crypto/trading/) was not text-readable in this audit; current Chase schema establishes market/limit scope only, not complete provider capabilities.
- Fidelity and Trade The Pool: no verified account-applicable execution API reference recovered; explicitly U rather than fabricated support.

## Qualification order

Aqua first: finish exact-account risk/cost/margin capability evidence, disposable PostgreSQL concurrency, mocked response interruption/recovery, then owner-approved physical acceptance. Entry/amend preview is not executable. No hardcoded replacement account and no automatic grants.

Next, recover existing Kraken and Robinhood flows under their own permissions, then IBKR session/account/contract-ID handling. Coinbase, Webull, Fidelity, Crypto.com and Trade The Pool require verified authorized contracts/adapters where absent; do not implement unofficial replacements or pretend metadata is execution.

Each provider requires separate authorization, accepted account identity, bounded risk and quantity, explicit confirmation, durable one-shot submission, acknowledgement plus independent readback, fill/partial/cancel accounting, and restart/manual-override tests. Native protection versus client-maintained protection must be explicit. No ML/Observer/Auto Trader/Copy Trader/Razer prerequisite. A disconnected broker disables affected actions without hiding other providers.
