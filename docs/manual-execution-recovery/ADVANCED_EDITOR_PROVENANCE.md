# Advanced Manage Trade recovery: provenance, November 29, 2026

Physical owner evidence: account-selection crash test PASSED; basic official Aqua editor opens and accepts input. Advanced editor acceptance remains FAILED/OPEN. Input persistence is local draft behavior, not broker-confirmed SL/TP. No amendment submitted.

## History examined
- cdc7e3be548e83bb53873005f506ecd7cd9689d9, August 11: workspace initialization/navigation. TradingWorkspaceView renders AquaTradeActivityPanel with onLivePositionRefresh; panel opens AquaPositionManagementSheet.
- 09c824cf093b13a75cfbedd74def05ad458dd669, August 12: grouped trades/Trader OS context. Does not introduce a dial editor.
- b5f005be2867b1f32220babb3109017279486ada, July 27: percentage-based protection, P/L estimates and multiple-position protection additions.
- d1fac48: later multi-position protection changes.
- All locally available refs searched for Swift Slider, DragGesture, wheel picker, PriceDial, setProtectionPrice and related protection history. No stop-price dial/slider implementation established. Percentage steppers exist; profit-preference sliders in TradeActionSheet are not stop-price controls. This is not proof that an uncommitted/external implementation never existed.

## Actual navigation and implementation
Historical Trader Workspace -> AquaTradeActivityPanel -> selectedPosition sheet -> AquaPositionManagementSheet. The panel has a foreground-only ten-second position refresh and refreshSelectedPositionSnapshot. The editor has current price, manual SL/TP fields, percentage steppers/actions, break-even, P/L estimate, symbol/portfolio scope, partial/full close and confirmations.

TradeActionPanel / TradeActionRow use the title Manage Trade and route to TradeActionSheet. That sheet modifies stored trade records using updateTrade; it is not a substitute for official broker mutations. TradingWorkspaceViewModel supplies account/position/market context, not a separate advanced editor.

## Confirmed current wiring loss
AquaOfficialPositionEditor in Views/BatCave/AquaTradeActivityPanel.swift maps target ID, symbol, account, side, volume, entry, SL and TP, but not current quote/profit. It passes instrument:nil, sessionOpen:nil, matchingTargets:[] and portfolioTargets:[]. Thus historical current-price/estimate/volume-step/related-position capabilities lack data even though the same editor source survives. The official adapter does not inherit the old panel's refresh task. These are confirmed source findings; no fabricated quote or inferred protection is acceptable.

## Recovery constraints
Reuse AquaPositionManagementSheet; no replacement editor or redundant Internal Workspace route. Feed exact account/connection/target provenance, qualified quote and timestamps, native instrument precision/volume constraints through the existing read path. Foreground refresh must cancel/invalidate on dismissal, background and identity changes without resetting user drafts; quote changes must not silently move a drafted stop. Do not use original entry as a purported current quote.

Bulk: old symbol/portfolio targets could span active accounts. Do not restore that transport or scope. Select explicit native target IDs only within the chosen canonical owner/account/connection and ticker; each needs independent qualification, owner confirmation, durable intent, acknowledgment and readback. Partial success/unknown remains per-position; never retry ambiguous mutations or claim one confirmation protected every target.

Original P/L estimator divides broker profit by price displacement and formats USD. This is an estimate, not qualified contract economics; use only justified provider evidence/currency, otherwise unavailable. No guessed contract multiplier.

## Status
Investigation documented; no additional editor implementation or live activation performed in this pass. Full requested historical dial interface has not been located. Known historical features can be recovered from the existing component without claiming an unlocated dial was restored. Broker Room/Open Trades already share the official adapter; preserve chart routing and the account-selection stack boundary. Advanced live-price, account-scoped bulk, risk-estimate and physical navigation acceptance remain open.
