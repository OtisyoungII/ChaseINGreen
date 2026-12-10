# ChaseInGreen — P0 Operational Reliability, Broker Freshness and Resource Efficiency

The owner has completed another physical inspection across Aqua, Kraken, IBKR, Robinhood, Trade Home, Analyze, chart indicators, manual execution and Copy Trader.

The application is not operationally acceptable yet. Successful builds and isolated synthetic tests do not override these physical failures.

Do not create another trading workspace, replace the existing carousel, introduce duplicate features or abandon unfinished manual execution and Copy Trader work.

## 1. Preserve and consolidate existing work

- Inspect the current production backend, installed iOS build and all outstanding candidates.
- Include the previously qualified transaction-coordination repair `cc6a9a9` and separately evaluate resource candidate `3036c762`.
- Preserve unrelated work and existing account authorization.
- Update FEATURE_REGISTRY.md and REGRESSION_REGISTER.md with every failure below.
- Establish a measured baseline before making additional changes.

## 2. Resolve outstanding transaction reconciliation

Physical evidence from November 30 at approximately 10:47 PM:

- Aqua account 317960.
- BTCUSD position W9340618295287010.
- Position quantity 0.05 BUY.
- Requested partial closure 0.01.
- Permission saved.
- Management gate ON.
- Entry gate OFF.
- Review exact action disabled.
- Submission or reconciliation unresolved warning.

Trace the durable transaction record, broker acknowledgment, current position and independent closure history.

Determine whether this represents an actual unresolved submission, a completed transaction awaiting reconciliation, or incorrectly retained application state.

Never automatically resubmit an ambiguous transaction. Do not clear unresolved records simply to enable buttons.

Ensure an unrelated unresolved transaction does not unnecessarily disable all other account management, while preserving duplicate prevention and exposure safety.

## 3. Implement intelligent broker synchronization

Audit and reuse existing synchronization infrastructure before introducing anything new.

The application must recognize:

- Foreground versus background.
- Selected broker and account.
- Selected instrument and timeframe.
- Active trading and position management.
- Open exposure and pending orders.
- Idle and disconnected accounts.

Prioritize the account the user is actively viewing or trading.

Aqua requires particularly responsive updates because the owner actively scalps and manages positions there.

Use supported streaming where available and bounded adaptive polling otherwise. Establish actual provider limits and measurable freshness targets.

Requirements:

- Automatically refresh selected accounts without requiring repeated manual Sync.
- Provide an explicit account-scoped Sync control for every supported connected broker.
- Deduplicate equivalent in-flight requests.
- Reuse sufficiently fresh account snapshots across screens.
- Separate market-data freshness from account-state freshness.
- Reserve capacity for management, confirmation and independent reconciliation.
- Cancel obsolete view requests and reject late responses after account changes.
- Prevent overlapping timers and duplicate subscriptions.
- Respect provider cooldowns and rate limits.
- Never label retained data as live.
- Do not create permanent polling workers for every registered user.

The application must remain responsive while switching brokers, inspecting positions, opening charts and managing trades.

## 4. Broker-specific physical failures

### Aqua / MatchTrader

Opening Analyze immediately after viewing a recently observed position resulted in RATE_LIMITED and an empty Live Market panel.

Investigate the complete request sequence and distinguish local admission exhaustion from actual provider throttling.

The owner should not need to manually synchronize repeatedly during an active trading session.

Restore responsive account data, instrument discovery, quotes, candles, positions, orders and management without exhausting transaction capacity.

### Kraken Purse

Account evidence remained dated November 30 at 8:48:52 PM when inspected the following morning.

Investigate the previously repaired or restarted connection independently of Kraken Business.

Identify whether the failure is authentication, worker lifecycle, scheduling, provider transport, persistence, normalization or iOS state.

Do not reconnect or request new credentials unless evidence establishes that it is necessary.

### Kraken Business

Retained holdings displayed missing prices, cost basis, currency and observation timestamps.

Determine which fields the provider supplies and which require legitimate derivation.

Verify exact account isolation. Investigate whether holdings from Business can appear while Purse is selected.

Do not invent missing values.

### Robinhood

The owner deposited funds and purchased BTC specifically to test integration.

The physical interface shows:

- No visible account Sync button.
- Connection needs verification.
- Refresh failed.
- Holdings unavailable.
- Retained buying power.
- Incorrect IBKR-specific monitoring language inside the Robinhood workspace.

Restore supported account refresh and holdings ingestion. Determine exact Robinhood API coverage, including distinctions between crypto and other account products.

Do not claim unsupported brokerage functionality.

### IBKR

Currently appears to be the strongest integration from the owner's physical inspection.

Preserve working ingestion and account separation.

Investigate incomplete observation timestamps and freshness reporting without disrupting the existing Windows Gateway or uploader.

## 5. Repair chart and indicator regressions

The owner reports recurring crashes and unavailable charts when changing timeframes with RSI, Bollinger Bands and MACD enabled.

This has been occurring since introduction of the new carousel.

Reproduce on the physical iPhone and inspect crash logs, Swift concurrency, chart state, candle array replacement, indicator calculations, view identity, subscriptions and memory retention.

Requirements:

- Preserve selected indicators across timeframe changes.
- Recalculate indicators against the correct candle series.
- Handle insufficient history and empty responses safely.
- Reject delayed responses from previous instruments or timeframes.
- Preserve exact account and instrument context.
- Keep existing chart navigation from Trade Home and Broker Room.
- Do not create another chart implementation.
- Do not silently substitute unrelated provider prices.
- Clearly distinguish analytical market data from executable broker quotes.

Test rapid and repeated timeframe changes with indicators enabled individually and together.

Include portrait, landscape, broker switching, background/resume and returning from Analyze.

## 6. Finish manual trading and Copy Trader

The owner still requires working manual BUY, SELL, protection, break-even, partial closure, full closure and pending-order management.

Continue resolving the actual entry economics, margin, costs, account restrictions and provider qualification blockers.

Do not substitute additional interface screens for working execution.

Simplify the existing manual order ticket:

- One authoritative quantity input.
- Clearly selected BUY or SELL.
- Market, Limit and Stop where supported.
- Current broker price.
- SL/TP inputs and calculated impact.
- Estimated margin and modeled risk.
- Clear review and final confirmation.
- Advanced administrative information collapsed.

Preserve required safety checks. Clearly distinguish Chase risk policy from broker requirements. Do not silently change risk policy.

For Copy Trader:

- Coordinate account eligibility with the authoritative account registry.
- Immediately invalidate disconnected or revoked followers.
- Never silently substitute accounts.
- Never automatically reactivate copying after reconnect.
- Preserve intended master 317960 and followers 317961/317962 as configuration only until independently verified and explicitly activated.
- Complete dispatch, exact follower-position mapping, protection propagation and reconciliation.
- Never turn a follower closure into an opposite-side opening trade.
- Never copy historical positions as new entries without separate explicit authorization.

## 7. Attribute memory consumption to its actual source

The owner is currently the primary connected multi-broker trader. Production memory growth under this workload is unacceptable and remains unexplained.

Previous production observations reached approximately 429 MiB on a 512 MiB service.

Measure separately:

- Each provider connection and worker.
- Account discovery and synchronization.
- Market-data caches and candle retention.
- Observer and ML activity.
- Database sessions and connection pools.
- Serialization and temporary allocations.
- Background tasks and subscriptions.
- Retry queues and unresolved transaction recovery.
- Memory retained after disconnect, archive and account switching.

Distinguish Python allocations, native allocations, process RSS, database resources and iOS device memory.

Use bounded, low-overhead diagnostics. Do not repeat diagnostic procedures that themselves cause OOM.

Produce before/after measurements and identify which components retain memory over time.

Do not claim a leak is fixed without sustained evidence.

Do not solve memory pressure by making active trading data unusably stale.

Preserve the established Razer research-storage separation. Do not introduce unlimited research backlogs or production database fallback for raw research.

## 8. Scalability qualification

Test realistic multi-broker portfolios, not just lightweight authenticated HTTP users.

Run staged qualification for:

- One active multi-broker trader.
- Two active multi-broker traders.
- Five active multi-broker traders.
- Ten active multi-broker traders.
- Twenty-five active traders.
- 250 registered users with realistic mixed activity.
- Higher concurrency stress testing after smaller stages pass.

Include simultaneous Sync, charts, indicators, account switching, management preparation and synthetic transaction reconciliation.

Measure memory growth, CPU, database contention, provider request rates, freshness, response latency, failures and recovery.

Maintain the existing 448 MiB operating ceiling during qualification of the current 512 MiB infrastructure.

Stop escalating load when a lower stage fails. Report the actual bottleneck.

Do not recommend infrastructure purchases as a substitute for investigating resource retention.

## 9. Physical acceptance

Prepare a consolidated release candidate and a practical physical acceptance sequence covering:

1. Aqua automatically refreshing during active use.
2. Manage opening immediately after Sync.
3. Analyze displaying usable chart data.
4. Switching accounts without cross-account contamination.
5. RSI, MACD and Bollinger Bands surviving timeframe changes.
6. Kraken Purse and Business refreshing independently.
7. Robinhood exposing supported Sync and holdings functionality.
8. IBKR ingestion remaining functional.
9. Manual order preparation and transaction review.
10. Copy Trader eligibility reflecting account lifecycle changes.
11. Journal and Calendar retaining correct account history.
12. Sustained memory and responsiveness during the entire session.

Separate implementation, automated qualification, physical acceptance and owner acceptance.

Do not mark physical acceptance PASS based on compilation or simulated tests.

## Authorization boundaries

This authorizes investigation, local implementation, isolated testing and preparation of a consolidated release candidate.

It does not authorize production deployment, device installation, credential changes, live broker transactions, Copy Trader activation, Auto Trader activation, destructive database operations or infrastructure purchases.

Report exact commits, measured improvements, remaining blockers, deployment requirements and rollback procedures.

The goal is a functioning, responsive, scalable trading application—not additional diagnostic screens explaining why the application cannot function.