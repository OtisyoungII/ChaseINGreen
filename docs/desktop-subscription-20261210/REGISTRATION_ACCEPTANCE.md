# Registration identity and acceptance — December 10, 2026

Continues f16dad9 and backend f8f76cb; no completed chart/security implementation replaced.

## Confirmed cause and correction
Auth0 Universal Login already requests openid/profile/email. Backend skipped UserInfo when an email existed; the resolved identity and database model did not retain provider names. First registration now requests subject-matched UserInfo even with email present. Available names are stored separately from administrative aliases with source/capture time; existing names are never replaced. Exact Auth0 subject remains the account lookup key. Historical profiles missing at Auth0 cannot be reconstructed.

Admin accepts optional profile fields, searches/display names without dropping stable account references, and derives a seven-day registration count from actual creation timestamps. Invalid or future timestamps make the aggregate unavailable. Counts explicitly cover loaded records, not inferred revenue.

## Qualification
- Backend: 28 tests passed (one existing datetime deprecation warning).
- Swift: 496 tests, one existing skip, zero failures.
- Native macOS Debug and generic iOS Debug builds succeeded.
- Current native app launched preserving authenticated session. Users displayed 53 loaded accounts, 2 registrations in seven days, Free 51, Gold access 2, Apple 12, Google 34, Auth0 7. Current production lacks newer activity/source fields; those correctly remain unavailable.
- Screenshots captured in conversation: standard 900-point window, half-screen 855-point window and Fill 1710-point window. Dark/gold overview/table readable. Fill is not a verified native full-screen check.
- Exact minimum-size, true full-screen, complete carousel/chart/trading matrix remain open; earlier evidence is retained, not relabeled as new acceptance.
- Physical iPhone candidate installation requires explicit approval. Generic iOS build is unsigned. Physical iPad unavailable.

## Release boundary
Backend requires separately approved nullable profile-column migration before deployment; no migration/deployment performed. New Auth0 first authorization has fixture coverage, not a newly created production Apple account test. Held Apple release, AWS candidate, grants, subscriptions and broker orders untouched. No automated trading activated.
