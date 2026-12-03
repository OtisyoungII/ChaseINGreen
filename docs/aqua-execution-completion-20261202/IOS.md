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
