# ChaseINGreen shared product specification

## Change control

GitHub holds the source and specification. Production data comes from AWS. Test devices supply acceptance evidence. Start new features with a row in the platform matrix below. Record the shared workflow, design reference, calculations, API version and availability, and any platform exception with its reason. Implement applicable clients in parallel. Publish service contracts and deploy the supporting shared service before releasing a dependent client. Keep unavailable actions explicit. Never provision substitute infrastructure for a missing endpoint.

For each release record the source SHA, build number, signing identity reference, distribution channel, artifact digest, service compatibility, physical device results, performance measurements and unresolved gaps. Keep private observations, recordings, customer identifiers and credentials out of Git. Compare native screens against the same product state, including loading, empty, stale, denied and error states. Verify reduced motion, text scaling, compact and large windows, cold and warm startup and real customer workflows. Record marketplace review separately from engineering progress.

## Reference and native presentation

The current reference is [Apple 1.1.1](https://github.com/OtisyoungII/ChaseINGreen/tree/40ed855d53b9ae1706bb1c0f7ce92bb76cc1d740/ChaseINGreen). Use Tools/AppTheme.swift and Views/BatCave/BrokerRoomView.swift there. Use native typography and logical units, with Android sp for scalable text and dp for layout. The dimensions below describe the phone baseline. Verify larger layouts against the Apple variants.

- The brand image in Assets.xcassets/ChaseINGreenIcon.imageset/Group 3.png and Android drawable-nodpi/chase_icon.png share Git blob 8bc5bf62c689aa33dfae7ae024627f74ffffdb32.
- Normalized RGB values are gold (0.86, 0.65, 0.25), soft gold (0.98, 0.84, 0.48), rich gold (1, 0.72, 0.20) and deep black (0.025, 0.025, 0.035). Preserve the dark appearance and contrast.
- Trade Home has a 64-unit mark, 26 black-weight gradient title, 16 semibold subtitle, 16 inset, 14 gap and 24 corner radius. Follow the banner with account access, New Trade, Trader OS, authorized monitoring, Open Trades and Watching. Show the compact active account carousel for authorized users. Open only the tapped account in its broker workspace. Do not aggregate funds across accounts or expose a unified account screen. Use floating Trade Home and Discover navigation. Discover opens scanner, recent observations and market detail.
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

The table above records [Android build 7 evidence](android-7.md). The following broker update supersedes earlier dashboard totals and unified account navigation.

## Broker workspace correction · December 18, 2026

| Platform | Owner | Scope, evidence and remaining acceptance |
|---|---|---|
| iPhone and iPad | MacBook | SwiftUI BrokerRoomView and BrokerPositionIdentity at 2fce6447cb65b71e5c9b9a5b2b1dfd7a77b765ea. Compare the same account and observation on both device sizes. |
| macOS | MacBook | Shared Apple reference. Confirm desktop selection and broker status with the same account. |
| Android | Razer | Trade Home opens the tapped active account in its broker. Swipe to browse. One explicit selection opens details. Historical review cannot change the New Trade account. Physical evidence below. |
| Web | Owner pending | Apply the same identity and financial rules. Verify the web account selector and observation timestamps with the designated web owner. |
| AWS | MacBook | See private ChaseINGreenPY issue 6 for connection errors, roster persistence, capacity, Play and recovery status. No backend changes from Android. |

Never add account balances across funding types. Keep reported equity, buying power and confirmed personal cash separate. Only use matching broker evidence for a current read. When the observation is at most five seconds ahead, suspend until its timestamp and validate the original observation again. Reject future or expired observations. Never extend a snapshot's lifetime. Keep prior observations labeled.

### Motorola checks with the existing privileged session

- Build 10 at 1b59957e19b1da33796982aad12a73b4af380dc1 removed the unified route, portfolio request and totals. Verified Active, Archived, All, tap to reveal and swipe to collapse. The saved Aqua connection inventory loaded. One direct read failed the future timestamp check.
- Build 11 at e22aa3ea9266bb11f41d621bf062ec720e705061 verified a direct read at 21:57:54 UTC on December 18. The observation was 54 ms behind the device when decoded. No wait was needed on that sample. The roster still showed December 13.
- Build 12 at 02feb520055debbad8be8424462066a0cb52db65 decoded rosters and positions off the UI thread. Debug cold 3429 ms, warm 429 ms, restored session 1456 ms, home second frame 1293 ms, account response 8934 ms and complete dashboard 9765 ms. A separate local release APK signed for the existing test installation measured 1020 ms cold and 223 ms warm. The device had previously undergone an ART compilation experiment. These measurements are single runs.
- Build 12 verified Trade Home to the selected funded Aqua record, two distinct timestamps, order information and account controls. Capacity unavailable. Kraken Personal and Business returned error and stayed out of Active. IBKR had stale data. Robinhood Crypto lacked a known observation time. Rotation had 4 janky frames in 53 on the first release sample. Kraken entry had 18 in 35. No customer record, connection, order or subscription was changed.

### Android 0.13.0-internal (13)

Source 955df12ef17b4b3943a74a360e1b2cd521d2c749. Motorola local release APK SHA-256 C91C47F3E75D2EA30632BFA633BA8C0A1EC1C6B67384EC8E4F10513661B10C4F. Signed with the existing local debug certificate for in-place testing only. Assembly, release lint and 51 unit tests passed separately from device testing.

The Moto G Play retained its privileged session. Cold launch took 1199 ms and warm recreation took 208 ms. A rotation had 2 janky frames of 52. Kraken entry had 10 of 32. Historical review opened one record, then collapsed on swipe. The Aqua card changed from a stale December 13 roster observation to the selected account's verified December 18 22:09:48 UTC read. Capacity remained unavailable. No simultaneous iPhone observation was available. Retest entry smoothness and all ordinary customer journeys before distribution.

Distribution remains on hold. Confirm ordinary customer access and store entitlement, new connection workflows, Apple comparisons, data freshness, trading and founder acceptance. Android can inspect saved connections for each broker. New IBKR bridge approval and Robinhood key pairing remain incomplete on Android. Aqua and Kraken form submissions require authorized test credentials and have not been exercised.

## Coordinated broker recovery · pending physical acceptance

The [shared broker contract](https://github.com/OtisyoungII/ChaseINGreenPY/blob/09da58de35d78f7daff6e3bb8709ef3a10a03c65/docs/COMMERCIAL_BROKER_CONTRACT.md) governs every client. See [private owner coordination](https://github.com/OtisyoungII/ChaseINGreenPY/issues/6) for the serving revision and release decision. The Android changes after build 7 are source only. Keep build 7 immutable. Allocate a new version before packaging this source.

| Platform | Responsibility and next evidence |
|---|---|
| iPhone and iPad | MACBOOK compares exact selection, direct and persisted timestamps, Calendar day scope and fees after recovery. The iPhone parent check does not establish tablet acceptance. |
| Android | RAZER implemented explicit sync, catalog, Kraken receipts and Calendar detail checks. Unit tests passed. Device retest held by release owner until compatible deployment. |
| macOS | MACBOOK verifies the same wire data, UTC timestamps and account-scoped history under the protected execution release. |
| Web | Surface and owner still require confirmation. Apply the same checks to any supported consumer. |
| Shared backend | MACBOOK execution workspace exclusively controls the freeze, PostgreSQL verification, release and activation. RAZER observes only. |

For authenticated retest after the owner confirms service compatibility, capture the exact task digest, SHA, build, UTC interval, safe request identifiers when present, response status and elapsed time. Never publish customer data or tokens.

1. Compare the same authenticated subject, canonical UUID, connection UUID and native account on both devices privately. Verify filtered accounts, changing selection mid-request and returning to the original selection.
2. For internal access compare a passive Aqua read with explicit POST /match-trader/accounts/sync. For ordinary Gold use only the selected BOUND intake and POST /match-trader/readonly/connections/{connection_id}/accounts/{canonical_account_id}/sync without a body. Reload the roster after persistence. Confirm the server observation advances and matches across devices. Check explicit empty and populated states. Use capacity only with matching observation, currency and valid rule and expiry.
3. Verify POST /match-trader/instruments with identical binding. Confirm exact native symbols and 120-second maximum reuse. Check 409 revalidation and 429 Retry-After handling. Catalog membership never establishes an executable quote.
4. Sync Kraken Personal and Business separately using POST /crypto-brokers/kraken/sync. Check ownership, connection and broker truth, snapshot readback, partial valuation, incomplete history, and no timestamp advancement after failure. Legacy captured_at is UTC even when the adapter omits the offset.
5. Compare Calendar dates, timezone and account scope, then day details including individual executions, commission, fees, currency and confirmation. Do not infer closure or realized profit from a fill. Verify totals against the same server response and keep unknown amounts unknown.
6. Independently verify the scheduled worker owner, successful research ingestion and remaining database errors. Keep automated execution disabled. Only the founder selects and submits live transactions. Do not time a simulated response as a real fill.

## Android 15 internal follow-through

Razer retained the approved build 13 navigation, record handling and financial labels. The changes below affect rendering only. Source [d3d9930](https://github.com/OtisyoungII/ChaseINGreen/commit/d3d993005daff0467cd6571fb943db1722d606de) produced 0.15.0-internal, version code 15. Local Motorola APK SHA-256 72EA876B7172C00F487FEAD56DEFDB6B68587957789D110DFE38971D19C32C76. The local test signature preserved the installed identity and data. No Play release. Release assembly, vital lint and 51 unit tests passed independently of device acceptance.

### Motorola frame evidence

Physical Moto G Play with the existing privileged session, used only for profiling. Android gfxinfo counters were reset before each centered Kraken tap. These are separate samples, including the first draw. Do not infer customer authorization from these runs.

| Version | Janky frames / rendered | Frame p95 in ms | First frame in ms |
|---|---|---|---|
| 13 | 13/62, 13/40 | 73, 150 | 202, 189 |
| 14 at 23612af | 1/51, 1/53, 1/53 | 32, 30, 30 | 198, 123, 118 |
| 15 | 1/51, 1/53, 1/53 | 34, 29, 30 | 131, 74, 71 |

Build 14 removed the tap ripple and kept neighboring surfaces at their original size while fading. Build 15 prepares the measured Kraken workspace after 900 ms centered, without placing it or fetching broker data. First entry still missed one deadline. Test immediate taps during preparation, return from history and cold entry with ordinary Gold. Compare against the original 850 ms curve. Run [the frame collector](../../android/play/profile_broker_entry.py) with Python and ADB on PATH. It only resets and reads package frame counters and checks foreground focus. Capture at least three separate entries. Build 15 startup samples from Android activity manager were 929 ms cold and 197 ms warm. These single observations measure activity launch, excluding completion of network requests.

### Physical parity and release gates

1. MacBook supplies the physical iPhone build and redacted recordings from Trade Home through rotation, Kraken entry, account swipe, tap to expand, archive review and return. Razer captures matching Motorola states with the same account scope and text size. Compare card alignment, neighboring cards, clipping, controls, currency and timestamp semantics, selection and transition timing. Record each paired result. Physical Apple evidence is pending. iPad and macOS stay with MacBook for native checks. Web owner confirmation is pending for equivalent Gold gating and selection.
2. Require the execution owner to identify the qualified backend commit, ECS revision, approved ordinary broker capabilities and clearance in [issue 6](https://github.com/OtisyoungII/ChaseINGreenPY/issues/6). Review [the route findings](https://github.com/OtisyoungII/ChaseINGreenPY/issues/6#issuecomment-7854955137). Preserve restricted enrollment and execution permissions.
3. After clearance use an existing ordinary Auth0 Gold test identity on both devices. Confirm the same subject privately and require is_gold true, is_admin false, is_secret false and is_banned false from /me. Stop on any mismatch. Record redacted route status and latency for roster, provider inventory and authorized selected-account reads. Check Active, Archived and All, swipe without substitution, one expanded record, matching direct and retained timestamps, balance class, open positions, orders, capacity and history. Confirm no execution during review. Repeat with ordinary Free to verify denied access. Do not store credentials, raw account identifiers or payloads.
4. Build 15 has Play purchases disabled. Before any store test obtain separate owner confirmation of qualified GET /me/google-play-subscription/context and POST /me/google-play-subscription/sync, license tester setup and founder approval for the test pathway. Follow [Play readiness](../../android/play/PLAY_INTERNAL_READINESS.md). Verify an eligible ordinary Free tester starts without Gold. Check cancellation and pending outcomes before successful test checkout. Require server verification and matching /me Gold after purchase, restart and restore. Confirm restore is idempotent and cannot transfer access to another subject. No real charge, customer invitation or distribution during the hold.

## Android commercial qualification • builds 16 through 18

| Version | Published source | Scope |
| --- | --- | --- |
| 0.16.0-internal | 4c88070720f541fbe6f9435a2de53cb3ea8497c6 | Owner-bound verification, receipt freshness, Robinhood pairing |
| 0.17.0-internal | b347cdc13a188cf1b1ea66b78d5305387f38d453 | Ordinary Gold read-only sync, retained intake retries, free margin, Play errors |
| 0.18.0-internal | 6d2906360a8523f1d0366e824fe28a7617e4fbd8 | Device-derived Baseline Profile, renewal terms, subscription management and deletion warning |

Build 18 signed AAB SHA-256 8DC90B1403E5DB7F8F4C0A03DBC42B5F97EE45ED8E41513906DE5A48184528E8. The upload certificate matches the release record. JAR verification succeeded for 519 payload entries. The signer is self-signed without a timestamp. Both baseline profile files are included. The Motorola uses the locally signed release APK for in-place updates, distinct from a Play installation. Build 18 passed release lint and 57 JVM tests. No Play upload, licensing transaction, customer invitation or distribution.

### Physical observations

Moto g play (2023), Android 13, internal role only. No customer acceptance. All timings are individual Android activity manager or gfxinfo samples. Activity launch excludes time to authenticated data. Different frame counts and compilation conditions preclude a causal comparison.

* Build 16 restored a session, displayed the one-hour chart with 80 OHLC candles and opened a review-only Aqua ticket. The instrument request returned 429. Direct Aqua evidence was newer than the saved roster. No server persistence claim follows from that read.
* Build 17 cold 844 ms. Batcave first-open p95 400 ms on just six frames. Rotation to Aqua had 3 janky frames of 67. Kraken entry had 1 of 51, p95 29 ms. Active and All views distinguished historical records. Subscriptions had 2 of 11, p95 150 ms.
* Build 18 cold 808 ms after installation. After explicit app-only ProfileInstaller and speed-profile compilation, cold 645 ms, warm Activity recreation 152 ms with unchanged process and hot resume 86 ms. Subscriptions separated internal access from payment, with 2 of 11 janky frames, p95 73 ms. Batcave navigation had 3 of 92, p95 77 ms. Kraken entry had 1 of 50, p95 27 ms. Further repeated first-entry and ordinary customer measurements are needed.
* Android profile rules contain only app method and class descriptors from Motorola build 17. Re-capture after material navigation changes. Do not use local profile compilation as evidence of Play delivery.

### Shared acceptance

* RAZER owns Android phone and tablet. Only the phone was attached. Verify a non-privileged account, signup, login, enrollment, explicit owner sync, exact persisted observation, subscription purchase and restore after clearance. Manual tickets remain review-only. No live latency measured.
* MACBOOK owns iPhone, iPad and macOS. Apple reference 40ed855 includes 1.1.1 archive inputs. Broker recovery reference 19ffa82 separates roster lifetime and sync receipts. Compare the same account and timestamps side by side after clearance. Physical Apple comparison pending.
* Web uses the same identity and subscription contract. Web owner and device evidence pending through the release owner. No separate entitlement grant or provider workaround.
* Shared service owner coordination is in [issue 6](https://github.com/OtisyoungII/ChaseINGreenPY/issues/6#issuecomment-7880053247). [Review e7cb346](https://github.com/OtisyoungII/ChaseINGreenPY/blob/e7cb34699f0b8a600b06148aea3d95dd88b3e34c/docs/COMMERCIAL_RECOVERY_ACTIVE13.md) excludes AquaPerps. No credential collection or dispatch pending provider approval and a new shared contract. Wait for live release and billing test clearance. Gold never grants Auto Trader.
