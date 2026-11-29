# Broker functionality physical acceptance — FAILED

Owner inspected installed ChaseInGreen 1.1 (15), source cf40da8 plus preserved canonical edits. 317960 actual trades absent, Calendar All History blank, manual entry/exit/scaling/protection unavailable. Pause navigation tests. Gold real-trade Playback remains unresolved; Admin replay is not a substitute.

Local correction: TradingCalendarView now shows the account scope and an explicit Show all my accounts / Return to selected account button. All dates does not mean all accounts. Requests reuse existing owner-isolated Calendar endpoint and existing account/owner cache keys and response-generation guards. No broker sync, mutation, history import or fake data. This is not a solution for missing 317960 ingestion.

Six CalendarDaySelection tests pass; canonical physical iPhone destination Debug build succeeds with one AppIntents metadata warning. The new scope control is not installed or physically accepted. Tests cover existing day selection behavior, not an end-to-end production history assertion.

Acceptance when backend prerequisites are met: select317960, inspect explicit selected-account scope, use All dates; choose Show all my accounts and verify preserved owner history; return to selected account; switch accounts and verify no previous account response persists. Compare fresh broker positions/balance/equity/protection with normalized records before attempting execution. No trade required for read acceptance.

Backend candidate 5b1aa585a4dffa083499db8b8a7c2d4e1998dbba includes the undeployed read routing, ingestion, containment and manual risk work. Production remains349d2c687283254f4205f3b4e1822c03de6e332d. Physical disk/WAL headroom unknown, memory near512MiB limit, current authenticated provider parity unverified. Manual entry/amend and live copying remain incomplete and disabled. See backend docs/manual-execution-20261129/PRODUCTION_ACTIVATION_20261129.md for exact evidence and rollback.
