# Aqua execution receipt correction — December 2

Existing New Trade / Manage Position only. Decode optional safe broker receipt and exact readback state; show native pending acceptance separately from fill. Rejected actions do not remain in unresolved management state; every new attempt still requires a new owner-reviewed intent. Legacy responses still decode. Break-even label identifies the existing entry-price action as before costs; no net break-even claim.

Changed source: Models/ManualPositionManagement.swift, Views/BatCave/AquaTradeActivityPanel.swift, Views/BatCave/ManualPositionManagementView.swift. Tests: AuthorizationTests/AquaExecutionReceiptTests.swift plus existing manual management tests (12 pass). Physical iPhone 15 Pro Debug build succeeded during qualification. No installation, launch, live action or physical acceptance in this task. Backend receipt fields are additive; no account or authorization changes.

Physical acceptance OPEN: exact pending versus filled state, clear broker rejection, same account/position retained, independent broker confirmation and Journal parity. Deployment and installation require separate approval. Existing safe callbacks/session fencing and controls preserved. No Copy/Auto development or activation.
