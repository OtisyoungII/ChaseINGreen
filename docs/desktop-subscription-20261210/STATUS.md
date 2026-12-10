# Desktop and subscription investigation — December 10, 2026

Status: PARTIAL; not release acceptance.

## Confirmed rendering defect and local correction
The running native macOS application reproduced the white Users destination with invisible record text. AdminHome opened a bare ScrollView outside AppBackground, while AppTheme supplied fixed white foreground colors and forced dark appearance in other destinations.

Local correction: macOS semantic surface/text/field colors, system appearance, themed and width-bounded Users destination, native desktop table retaining existing search/filter/pagination/detail actions. iOS uses the unchanged color branch and existing rows. Administrative Plan picker renamed Administrative access, explaining that Gold override is not an Apple purchase and lasts until removed. No grants or entitlement rules changed.

Observed corrected native app: authenticated session preserved after restart; Users table, labels and filters readable in current light appearance. Before/after screenshots were captured in the tool transcript. Dark appearance, window-size matrix, detail interactions and mobile physical acceptance remain open.

## Subscription evidence
Backend baseline 0cd1515: effective_access_service requires verified, active, unexpired Apple evidence unless independent owner/admin authority applies. admin_plan_override=gold/admin independently supplies access; selecting Gold in Admin is therefore not proof of purchase. This is a possible explanation, not the established cause for the affected iPhone. Exact account identity was requested for targeted read-only inspection; no customer record was changed.

App Store Server Notifications Production/Sandbox were previously observed unset in the accepted compatibility audit. They remain a lifecycle qualification gap; this work did not change their configuration.

Local controlled checks: 32 AppleEntitlementPolicy/SubscriptionAccountPresentation tests pass; 14 backend effective-access/Apple route-contract tests pass. These do not constitute an end-to-end Apple renewal/refund/restore test.

## Build evidence
Native signed macOS Debug: BUILD SUCCEEDED (/tmp/cig-desktop-20261210.log).
Generic physical iOS/iPadOS Debug, signing disabled: BUILD SUCCEEDED (/tmp/cig-desktop-ios-regression-20261210.log).
Tests: /tmp/cig-subscription-tests-20261210.log and /tmp/cig-entitlement-backend-20261210.log.

## Remaining scope
Targeted production entitlement trace; full controlled lifecycle matrix; desktop navigation/sidebar, compact branding, carousel sizing and charts; all requested window sizes and appearances; iPhone/iPad physical regression checks. Existing CandleChartView already has pan and magnification, which must be reused rather than replaced. No claim of completed desktop redesign or operational trading acceptance.

Held public release, frozen AWS candidate, production entitlements, broker grants and automation are unchanged. No deployment, upload, purchase or broker mutation occurred.

## Continued implementation — December 10, 2026, approximately 01:05 EST

Local source extends the existing Users destination and detail route, not subscription authority. Added sortable macOS identity/access columns, source filters, adaptive secondary columns, bounded table height, a responsive diagnostic grid, administrative-change confirmation, and retained access-history display. Legacy backend fields decode as unavailable. Administrative, recorded Production Apple and recorded Sandbox evidence are distinct; these are not revenue totals. Platform/version comes only from observed client event metadata, never the admin-assigned version label.

The companion backend branch `repair/admin-subscription-diagnostics-20261210`, based on `0cd1515b852269011e88500ac99f8a44ab5fe85d`, adds optional stored verification/environment fields, latest owner-scoped client activity metadata, and bounded Admin-only access history. Access edits append an atomic audit event to the existing event store. No migration, new entitlement authority, Apple purchase/cancellation, or production change is included. Start, renewal, cancellation and revocation dates are not persisted by the existing verifier and remain unavailable. Per-account trading grants are not yet exposed in this inspector and remain explicitly unavailable; membership is not trading permission.

### Actual read-only account evidence
Authenticated Mac Admin inspection found the candidate tester with no administrative override (Automatic), recorded Gold, an Apple monthly product and recorded expiration 2026-12-10 16:26 UTC / 11:26 EST. That expiration was future at inspection. This is not proof of current Apple status: the deployed Admin contract omits environment and verification timestamp. Owner confirmation that this is the affected Free-iPhone identity is still pending. No account was changed. The available local read-only database connection failed before querying because its configured role cannot log in; no role repair or write was attempted.

No confirmed cause of the reported iPhone Gold defect can yet be assigned. The inspected account does not support an administrative-override explanation. Missing server notifications remain the previously recorded lifecycle gap, not proof of this symptom. Safe next action is identity confirmation and read-only evidence through an approved diagnostics deployment or a working authorized read connection; no downgrade is justified by these observations.

### Desktop behavior and qualification
- Compact Mac branding/actions, bounded dashboard width and wide two-column content; mobile branch retained.
- Uniform bounded carousel card dimensions, expanded detail width capped. Full physical carousel matrix remains open.
- Existing CandleChartView pan/magnification retained; Mac time zoom, price scale, chart height, auto-fit, and source-candle inspection added.
- Native runtime confirmed a selected real loaded ABTC candle at 2026-12-03T15:30:00Z with exact source OHLC, closed status and Yahoo provenance. This historical analytical candle is not executable broker pricing.
- Native light appearance Users search/detail and readable rows verified. Dark appearance detail and Trade Home were inspected earlier in this continuation; system appearance restored to Light.
- Half-screen arrangement observed. An attempted corner resize did not resize the window: minimum/intermediate/full-screen matrix is NOT marked passed. Device iPhone/iPad physical regression remains open.
- Screenshots are retained in the tool transcript (Trade Home, Users, customer detail light/dark, chart and crosshair). No standalone screenshot file is claimed.

### Regression evidence
Swift package: 490 tests, 1 skipped, 0 failures (`/tmp/cig-desktop-tests-final-20261210.log`), including legacy Admin payload handling, environment labels, candle edge/empty/viewport selection tests. Backend: 24 passed (`/tmp/cig-admin-backend-final-20261210.log`), covering source classification, expiration, read-only projection, Admin-only bounded history, owner-isolated activity and audit preservation of Apple subscription identifiers. These are software checks, not fresh Apple lifecycle or broker execution acceptance.

Final native macOS and generic iOS/iPadOS builds both succeeded, including the diagnostic-grid layout change; logs are `/tmp/cig-admin-grid-mac-20261210.log` and `/tmp/cig-admin-grid-ios-20261210.log`. No deployment, iPhone installation, App Store upload/submission, purchase, customer entitlement edit, broker mutation or automation activation.

## Confirmed acceptance evidence — December 10, 2026

Owner confirmed the affected tester identity. Read-only Render evidence at 01:51:53 EST and 01:53:41 EST established active Sandbox monthly Apple evidence, Automatic administrative access, and expiration at 11:26 EST today. Last successful verification advanced to 01:53:25 EST. The production commercial predicate excludes this account from paid Gold. Gold is explained by currently valid Sandbox evidence at observation time; expired-access persistence and automatic renewal were not demonstrated. Production remains 0cd1515. Companion evidence/tests are committed in backend 33ca588; no production account was changed.

Ten isolated lifecycle/HTTP-contract tests were added: immediate expiration, exact boundary, revocation, override removal with/without valid Apple access, renewal replacement, owner mismatch and real Admin route serialization. Combined backend suite: 34 passed. Focused Swift entitlement/Admin/chart suite: 43 passed. These do not replace physical expiration or Apple refund/restore acceptance.

Native acceptance confirmed readable light/dark Admin detail, search, Gold filtering and access sorting. Actual production product/expiration/override agree with database evidence. Environment/source/verification and audit history remain explicitly unavailable through the old production Admin response; the new backend contract has local HTTP acceptance only.

Carousel inspection found adjacent-card offsets scaled with the entire desktop window, pushing neighbors away at large widths. macOS now caps neighbor spacing at 330 points while preserving mobile spacing. A white principal title replaces the unreadable native black title in this dark room. No broker routing, authorization or trading behavior changed.

Window evidence: half-screen and maximized Fill inspected; these are not proof of the minimum supported width or true full-screen Space. Screenshots captured in tool transcript. Remaining acceptance: exact minimum/intermediate sizes, complete chart gesture matrix and physical iPhone/iPad candidate tests. Connected phones contain 1.1(2612.9.1) and 1.1(2612.3.1), not this candidate. No physical iPad is available. No phone installation was performed. System appearance restored to Light.

Safe Free-tester path: use existing Apple Sandbox subscription management to disable renewal if available, then verify Free after authoritative expiration/revocation with no other valid grant. Do not infer that the ordinary App Store subscription link controls this Sandbox subscription. No cancellation or downgrade was performed. Notification endpoints remain a separately recorded lifecycle gap.

## Follow-up acceptance — December 10, 02:05–02:10 EST

Read-only production observation at 07:05:54 UTC: same active Sandbox monthly entitlement, no override, Gold stored/effective evidence, verification advanced to 07:05:12.687881 UTC; expiry unchanged at 16:26 UTC. This remains before expiration. No renewal, expiration or revocation transition was observed; no direct Apple response or affected-device cache was obtained. Do not claim real downgrade acceptance. First query used an incorrect table name and failed read-only; corrected query used model-declared app_users.

Native d4485d4: entered actual macOS full-screen through the window full-screen control. Time + and price-scale 1.5 operated; exact source candle inspected at 2026-12-04T17:30:00Z (O/H 4.71120024, L 4.63000011, C 4.63999987), closed Yahoo history. Reset restored scale 1; no execution initiated. Returned to half-screen using Window > Move & Resize > Left. Screenshots retained in tool transcript.

New observed defects: current-price and nearby analytical-price labels overlap in full/half-screen charts. Volume Evidence Unavailable appears green with Confirmed and Closed, available market evidence. MarketDetailView.patternStateCard applies generic authoritative state text without distinguishing this absence-of-volume-evidence type; do not mistake this display for verified volume. No source patch or fresh build was made in this acceptance-only continuation.

Minimum window remains unverified: source specifies 600x440, but native edge drag did not change the observed half-screen width. Complete dark chart/trading screen matrix, standard/minimum sizing and mobile candidate acceptance remain OPEN. Previous light/dark Admin and carousel checks retained; not rerun as new evidence. In-place iPhone d4485d4 installation approval requested separately; no installation performed. Physical iPad unavailable. Held Apple release, frozen AWS candidate and production remain unchanged.
