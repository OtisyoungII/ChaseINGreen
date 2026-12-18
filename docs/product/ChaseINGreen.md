# ChaseINGreen shared product specification

## Change control

GitHub holds the source and specification. Production data comes from AWS. Test devices supply acceptance evidence. Start new features with a row in the platform matrix below. Record the shared workflow, design reference, calculations, API version and availability, and any platform exception with its reason. Implement applicable clients in parallel. Publish service contracts and deploy the supporting shared service before releasing a dependent client. Keep unavailable actions explicit. Never provision substitute infrastructure for a missing endpoint.

For each release record the source SHA, build number, signing identity reference, distribution channel, artifact digest, service compatibility, physical device results, performance measurements and unresolved gaps. Keep private observations, recordings, customer identifiers and credentials out of Git. Compare native screens against the same product state, including loading, empty, stale, denied and error states. Verify reduced motion, text scaling, compact and large windows, cold and warm startup and real customer workflows. Record marketplace review separately from engineering progress.

## Reference and native presentation

The current reference is [Apple 1.1.1](https://github.com/OtisyoungII/ChaseINGreen/tree/40ed855d53b9ae1706bb1c0f7ce92bb76cc1d740/ChaseINGreen). Use Tools/AppTheme.swift and Views/BatCave/BrokerRoomView.swift there. Use native typography and logical units, with Android sp for scalable text and dp for layout. The dimensions below describe the phone baseline. Verify larger layouts against the Apple variants.

- The brand image in Assets.xcassets/ChaseINGreenIcon.imageset/Group 3.png and Android drawable-nodpi/chase_icon.png share Git blob 8bc5bf62c689aa33dfae7ae024627f74ffffdb32.
- Normalized RGB values are gold (0.86, 0.65, 0.25), soft gold (0.98, 0.84, 0.48), rich gold (1, 0.72, 0.20) and deep black (0.025, 0.025, 0.035). Preserve the dark appearance and contrast.
- Trade Home has a 64-unit mark, 26 black-weight gradient title, 16 semibold subtitle, 16 inset, 14 gap and 24 corner radius. Follow the banner with account access, New Trade, Trader OS, authorized monitoring, Open Trades and Watching. Keep portfolio totals and a compact selected account. Use floating Trade Home and Discover navigation. Discover opens scanner, recent observations and market detail.
- Accounts opens the immersive Broker Room. Preserve arches, perspective grid, orbital glyph, broker tint and partial neighbors in Kraken, Aqua, IBKR and Robinhood Crypto order. Android accent samples are #BAABFF, #8CF7EB, #FFABA3 and #B3EF91. Center the phone card at min(280, 72% width). Adjacent cards sit 52.5% of width away at 70% scale, bottom anchor, 20 degrees of yaw and perspective 0.35. Use the desktop spacing cap where applicable.
- Swipe at least 35 logical units with horizontal motion dominant, use arrows or tap a neighbor to rotate. Update indicators. Tap the front to enter the workspace. The room transition uses an 850 ms cubic Bezier (0.18, 0.80, 0.16, 1). Honor reduced motion. Back exits the workspace before leaving the room.
- Filter Active, Archived or All within the broker. Reviewing an account and selecting it are separate. Preserve the selection across navigation. Require explicit reselection when identity changes. Keep positions, pending orders, capacity, account history, New Trade, grouping and archive management scoped to that account.

## Shared service and numerical behavior

Use the authenticated AWS base https://api.otisexecutionsystems.com/chaseingreen and existing Auth0 identity. Validate the session through GET /me. Never log bearer tokens. Use the published service schema and the tagged clients together.

| Workflow | Contract and failure behavior |
|---|---|
| Account roster | GET /broker-accounts. Keep canonical account and connection IDs separate from account number and display nickname. Roster observation time describes stored data. |
| Aqua workspace | POST /match-trader/positions is a read. Bind account_number to the selected official account. Verify owner, account, connection, currency, completeness and timestamp before display. Do not infer zero from missing arrays. No execution permission follows from a read. |
| Refresh | Check foreground accounts every 30 s when due. Respect 90 s after a successful Aqua read and 120 s after failure. Reject future observations and ages of 120 s or more. Validate capacity independently against expiry and reset, with 20 s trailing and 120 s static maximum ages. |
| History | GET /trading-calendar and /trading-calendar/day/{date} with device timezone and selected account_key. Omit the key only for explicit all-account scope. An error leaves evidence unavailable. |
| Market | Keep timestamps and indicative pricing visible. Request quote and candles concurrently. Distinguish historical observations from executable quotes. The recent service is /opportunity-screener/market/recent. |
| Sizing | POST /position-size/recommend with fresh eligible equity, account_key, symbol, broker, side, entry_price and stop_price. Preserve the service recommended_size, dollar_risk and warnings. Validate account and symbol. Do not invent defaults or apply display rounding to calculations. |
| Entitlements | Purchase and restore require store configuration and backend verification for the signed-in customer. Keep access gated until verified. |

Entry and stop must be finite and positive. A buy requires stop below entry and a sell requires stop above entry. For entry 100 and stop 95 a buy is valid and a sell is invalid. Equal values are invalid. For positive allowance, capacity utilization is max(0, 1 − remaining / allowance). Multiply by 100 for display at one decimal place. Clamp only the progress bar to 100%. Remaining 25 of 100 displays 75.0%, and −5 displays 105.0%. A missing or zero allowance cannot establish utilization. Use account currency for money. Compare identical fixture inputs with service outputs before claiming calculator parity.

## Applicability and evidence

Reference means a published Apple source baseline, without independent device acceptance here. Review means applicability or implementation still needs confirmation. The web column makes no deployment claim.

| Feature | iPhone | iPad | Android 7 candidate | macOS | Web |
|---|---|---|---|---|---|
| Identity and dashboard | Reference | Verify layout | Restored session | Reference | Review |
| Broker Room and scoped reads | Reference | Verify layout | Aqua read verified, capacity unavailable | Reference | Review |
| Calendar | Reported failure | Verify | HTTP 500 | Verify | Verify shared service |
| Discover and chart | Reference | Verify | Scanner and chart observed, recent route absent | Reference | Review |
| Sizing and trading | Reference | Verify | Preview only, live execution unverified | Reference | Review |
| Commercial access | StoreKit review | StoreKit review | Google Play blocked | Review | Verify entitlement |

Use [Android build 7 evidence](android-7.md) for the current comparison. For subsequent increments update this matrix and link a new record without changing existing release tags.
