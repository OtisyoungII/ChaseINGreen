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
