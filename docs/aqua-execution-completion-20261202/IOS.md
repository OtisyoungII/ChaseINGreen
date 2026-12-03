# Aqua execution receipt correction — December 2

Existing New Trade / Manage Position only. Decode optional safe broker receipt and exact readback state; show native pending acceptance separately from fill. Rejected actions do not remain in unresolved management state; every new attempt still requires a new owner-reviewed intent. Legacy responses still decode. Break-even label identifies the existing entry-price action as before costs; no net break-even claim.

Changed source: Models/ManualPositionManagement.swift, Views/BatCave/AquaTradeActivityPanel.swift, Views/BatCave/ManualPositionManagementView.swift. Tests: AuthorizationTests/AquaExecutionReceiptTests.swift plus existing manual management tests (12 pass). Physical iPhone 15 Pro Debug build succeeded during qualification. No installation, launch, live action or physical acceptance in this task. Backend receipt fields are additive; no account or authorization changes.

Physical acceptance OPEN: exact pending versus filled state, clear broker rejection, same account/position retained, independent broker confirmation and Journal parity. Deployment and installation require separate approval. Existing safe callbacks/session fencing and controls preserved. No Copy/Auto development or activation.


## Owner-manual correction (supersedes mandatory-economics entry restriction)
Existing New Trade explicitly sends OWNER_MANUAL; fixed quantity and optional stop use broker validation without fabricated financial estimates. Automatic sizing remains QUALIFIED_RISK. Optional dollar confirmation fields decode nil. Combined protection requires both existing STOP_LOSS and TAKE_PROFIT permissions, not another grant. Existing chart opens the existing exact-account/instrument management sheet using medium/large detents. No new workspace. Verified actions request one coalesced ordinary account/history Sync; failed refresh does not erase broker result or retry mutation.

14 focused Swift tests passed; final generic arm64 iOS Debug build succeeded, codesign deep/strict verified. Otis's iPhone 15 Pro was unavailable, so no connected-device or physical pass is claimed. Version 1.1 (15), same com.APLDEVO.ChaseINGreen identity and development signing. In-place installation requires approval and connected/unlocked phone; never uninstall/reset.

Prepared artifact: /tmp/ChaseINGreen-owner-manual-20261202.zip
SHA-256: 285bde4ef9b2b922d23976388253e1480ed3da6807e7b63f8e51e05222e0d8d3
No deployment, installation, broker action, grant update or automation activation. Physical acceptance remains OPEN. Entry gate approval and fresh production preflight required. Broker-confirmed owner transactions, chart-sheet visibility and history parity must be physically checked before operational acceptance.


## December 2 physical failure correction
Existing New Trade Review now prepares once and displays the returned preview/frozen intent together, avoiding six redundant provider reads before a sixteen-read reservation. Final owner confirmation, exact identity/session fencing, unresolved-operation guards and independent reconciliation remain intact. No replacement editor. 19 focused Swift tests passed; connected-iPhone Debug build and signature verification passed. Physical acceptance FAILED/OPEN; no corrected installation yet. Backend evidence: PHYSICAL_FAILURE_1800.md.


## Second physical failure, 19:13 EST
FAILED on 3f0d21b/76fdad2. Existing ticket and individual management review now wait/resume only explicit admission-only preparation responses: <=3 resumptions, <=90s cumulative, cancellable, never confirmation/ambiguous-timeout retry. Existing status text shows delay. APIService decodes the preparation-only header. Same NewTradeButton route serves Copy master, Broker Room, Trade Home and chart. 23 focused Swift tests and connected-iPhone Debug/signature pass. No installation or broker action. Copy Trader remains unavailable/OFF. Physical acceptance still FAILED.


## December 2 fast manual ticket correction — physical acceptance FAILED/OPEN

Preserves the existing Aqua ticket/editor. Adds the existing candle chart with draft SL/TP overlays, owner-chosen price tolerance shortcuts, broker-step quantity/price controls, keyboard Done, collapsed advanced sizing, exact-ticket durable recovery and account-scoped quote caching. Same-direction protection remains within the selected account. No polling timer, automatic submission, grant change or automation activation.

Temporary inactive transitions preserve reviewed drafts. Actual backgrounding dismisses confirmation without deleting fields. The manual-entry host no longer drops master selection on a failed informational roster read; verified lifecycle invalidation still applies. These source-level reset paths are corrected; the exact historical screenshot transition is unproven. No December 2 app crash was present in available device crash logs.

65 focused Swift tests passed. The physical-iPhone Debug compile passed. New source is not installed. Expired final confirmation now produces an explicit message instead of returning silently. Native trailing, verified dollar-profit inversion where economics are absent, protection-line dragging, sustained on-device latency and actual execution remain unqualified. Visual chart lines are drafts, never proof of broker protection. Quote freshness ages from original provider timestamps; retained candles show their actual loaded timeframe.

Backend must be deployed first for /tickets/{intent_id}/status. A timed-out intent is never resent: the server must establish that it was unclaimed and its confirmation deadline expired before a new review is permitted. Owner approval is required for release and owner confirmation for every trade.

## December 3 binding failure correction (not installed)

Physical acceptance of f273186 remains FAILED/OPEN. Backend chart/quote binding rejects uppercase UUIDs; local backend repair compares UUID values. Existing manual ticket now initializes broker minimum/specifications, validates numeric fields, removes free-text existing-order IDs from new pending entry, keeps inactive copy configuration out of single-account execution, and collapses risk/tolerance detail. Optional protection uses fresh broker reference/precision; take-profit starts from the correct entry side. Intake labels distinguish read-only onboarding from manual authorization and research observation. Validation messages do not echo input.

36 focused Swift tests passed; final iPhone 15 Pro Debug build passed (one AppIntents metadata warning, zero compiler errors). No install performed. Authenticated provider-backed service reviews and 15m/1h candles passed in the backend investigation; this is not iPhone HTTP or live trading acceptance. Full evidence is in the backend DEC03_BINDING_RECOVERY.md report. Existing account grants and durable records preserved; automation OFF.
