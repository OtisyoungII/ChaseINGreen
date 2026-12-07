# Rejected purchase reconciliation — December 6, 2026

Physical acceptance remains FAILED; commercial release NO-GO.

A locally active, account-bound unfinished StoreKit transaction can coexist with a
Free/rejected server profile. awaitingDelivery and local product evidence deliberately
block a second purchase. Do not clear either to work around server rejection.

The previous sync path announced activation before server verification and repeated
that transition on subsequent foreground/update reconciliation. This correction uses
truthful checking text and a 15-minute in-memory suppression window for an unchanged,
nontransient rejected transaction. Explicit Retry remains available. A new transaction,
environment or account generation is not suppressed. Server-verified delivery clears
the window. Account changes clear it. Restart may perform a fresh check; no persisted
negative entitlement is introduced. Transient server failures retain existing recovery.
Transactions remain unfinished until server-confirmed delivery. No Gold is fabricated.

Validation: 34 focused policy/security tests passed; signed Release iPhone build
succeeded. Tests cover unchanged evidence, timeout, explicit retry, new transaction
and identity generation. No purchase, upload, installation or physical test performed.

The 19:20 EST production window contains six sync requests and a rejected Free profile;
it does not retain the exact rejection reason. Backend privacy filtering erased the
old formatted diagnostic. The matching backend narrow fix restores fixed safe codes.
Do not claim the receipt-verification defect is resolved until its actual reason is
observed and corrected. Do not submit 2612.6.1 or treat diagnostic 2612.6.2 as commercially
accepted. Existing archived 2612.6.2 predates this change and is not this candidate.

Request user agent 2612.4.2 conflicts with reported TestFlight 2612.6.1; unresolved.
No new owner test requested. All verification and duplicate-purchase safeguards remain.
