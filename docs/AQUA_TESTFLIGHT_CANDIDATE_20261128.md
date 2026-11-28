# Aqua onboarding / Kelvin TestFlight candidate — 2026-11-28

## Implemented

Aqua's existing provider selector now presents the official API-key connection as primary. The legacy password implementation remains available only inside a collapsed Admin section; no saved connection or credential was changed. Secret/Admin API intake authorization remains unchanged, including backend denial to Free/Gold. This is not a public Gold onboarding authorization expansion.

Existing intake UI now shows masked identity, name, bound/read-verification state, actual last provider-validation timestamp or unavailable, observation state and no execution grant. Detailed diagnostics, destructive disconnect and historical records remain expanded on demand. Existing bound accounts collapse the new-key field. Secure entry supports keyboard dismissal and a background privacy cover.

Name account is offered only for BOUND rows with both canonical and native identities. Canonical account aliases are loaded on opening; saving uses the existing owner-scoped alias endpoint, refreshes retained account evidence and dismisses the setup screen. Names are not credentials. No unverified intake can be named. End-to-end physical navigation to the account overview still needs acceptance.

## Build/error evidence

Before editing, the current canonical dirty working tree was rebuilt: Debug succeeded in /tmp/chase-aqua-current-build.log. No current compiler error reproduced. The latest three existing Xcode activity logs yielded no error diagnostic on extraction. Do not claim the owner's reported Xcode error is repaired without its actual diagnostic/reproduction.

Exact selectively staged source: 374 Swift tests passed. Focused backend alias/intake/legacy-isolation/Gold tests: 90 passed. Existing unrelated dirty source remains unstaged. No provider calls or credentials were used in tests.

Production remains 349d2c687283254f4205f3b4e1822c03de6e332d; PostgreSQL 18.7 lacks display_name. Backend release candidate 63bab453cd141e73d783c0846900aaab330038ea is not deployed. Migration qualification repeated on the already-installed local PostgreSQL 18.6: five tests passed; disposable schema removed and the locally started server stopped. Production was read only.

## Distribution boundary

Do not distribute this naming-dependent build against the current schema. Explicit owner approval is required for the additive migration and exact backend release. Use docs/BATCAVE_RELEASE_PLAN_20261128.md in the backend release branch. Rollback application to 349d2c6 while retaining the nullable alias column.

Current archive candidate is version 1.0 (14), com.APLDEVO.ChaseINGreen, iOS 18.5 deployment minimum. Build-number increment and final App Store distribution export/upload occur only after backend compatibility is verified, as requested. Local identities currently show Apple Development only; automatic/cloud distribution signing has not been validated. A development-signed archive is not a TestFlight-ready IPA.

Kelvin's TestFlight group membership and his Chase Secret/Admin authority are separate and currently unverified. Do not grant either implicitly. Free/Gold cannot use internal intake controls. TestFlight availability, real-device onboarding, name persistence across device restart, invalid/expired-provider UI and completed account-overview return remain pending physical acceptance. No upload/public submission was performed; no assertion that Kelvin can install this candidate.

Signed archive completed successfully at /tmp/ChaseINGreen-Aqua-candidate.xcarchive. codesign --verify --deep --strict passed. Actual signature: Apple Development, team 525SRF9A35. Verified archive Info.plist: canonical bundle, 1.0 (14), minimum iOS 18.5. This does not establish App Store distribution-signing eligibility or TestFlight processing.
