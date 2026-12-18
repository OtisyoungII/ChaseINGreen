# ChaseINGreen qualification record · 17 December 2026

[Shared product specification](ChaseINGreen.md) · [Previous component audit](../../android/PARITY-2026-12-12.md)

| Platform | Owner and applicability | Published baseline and evidence | Limitation and next verification |
|---|---|---|---|
| iPhone | MACBOOK · full product | ios-v1.1.1-2612.17.5 at 40ed855d53b9ae1706bb1c0f7ce92bb76cc1d740, SwiftUI reference | Founder reported Calendar failure. Retest after AWS correction and capture corresponding screens. |
| iPad | MACBOOK · tablet workflows | Shared Apple source, no independent tablet acceptance here | Verify split layout, gestures and account scope on device. |
| Android | RAZER · full product | android-v0.7.0-internal-7 at 8647e1f9d63718b58a8ddc4794f40cbc20aeaba9, Motorola debug acceptance in progress | Retest performance and blocked workflows with Play-signed install. |
| macOS | MACBOOK · desktop workflows | macos-v1.1.1-2612.17.6 at same Apple SHA | Existing execution assignment separate. Verify desktop controls and authenticated scenarios there. |
| Web | Owner pending explicit coordination · shared identity, data and calculations where supported | No web deployment or browser acceptance established | Confirm supported surfaces and existing release workflow with owner before changes. |
| Shared AWS | MACBOOK owns Calendar correction | Authenticated Calendar returned HTTP 500. Production schema includes Calendar and MatchTrader reads. | Retest selected and all-account scope after service release. Confirm ownership of missing Play and recent routes before rollout. |

## Build and distribution

Package com.otisexecutionsystems.chaseingreen, version 0.7.0-internal, code 7. Release AAB verified with existing upload signer. SHA-256 DD057FE93DA8D19733CD9D111948A14B7115E87BA74FF03D566400F0A3AF38B2. Separate debug APK installed in place on Motorola without clearing data. Android unit tests passed (37). Existing offline Play entitlement tests passed (12). Neither suite validates production purchase or restoration.

The accessible Play organization did not list this package. No upload, invitation, review decision or new listing. Production schema did not expose Google Play context or entitlement sync, or the recent market route. Verify the existing listing, approved products and backend verification before enabling checkout. Do not treat this candidate as commercially accepted.

## Device evidence

Motorola moto g play (2023) retained the authenticated customer session. The same selected Aqua account had a December 13 roster observation and a verified December 17 direct read. Both timestamps were visible together. Switching to Archived left the preview unselected. All and Active returned to the selected Aqua account. Positions and pending orders were explicit empty lists. Capacity remained unavailable. An empty list cannot qualify the controls for managing a populated position. New Trade opened journal and review-only draft choices. No account mutation, order submission, purchase or customer creation was tested.

The isolated emulator reached the signed-out landing page and Auth0 signup and login forms after a System UI stall. Hosted screens still displayed a development-style tenant name. Review customer-facing branding. No emulator customer credentials were used.

| Motorola debug sample | Time |
|---|---|
| Android cold / warm / hot launch | 4647 / 873 / 218 ms |
| Restored authentication and profile | 2476 ms |
| First dashboard second frame from entry | 1781 ms |
| Accounts / portfolio / complete dashboard | 3973 / 6694 / 6703 ms |
| Scanner / ranking | 3914 / 2825 ms |
| Quote / 80 candles | 583 / 812 ms |
| Selected Aqua direct read | 1895 ms |
| Composition to first frame, Home / Discover / Recent / Room | 25 / 196 / 100 / 49 ms |

Single samples, different starting points. Warm launch recreated the task in the same process. Reentry dashboard counters include time away and are excluded. No timed interactive login or touch-to-display trace. First carousel swipe had 20 of 20 janky frames (median 93 ms, p95 150 ms). A subsequent arrow transition had 3 of 50 (median 22 ms, p95 133 ms). Profile first-use rendering and offscreen layers on a release-equivalent build before judging motion parity. Preserve the SwiftUI timing curve.

No new infrastructure provisioned. Engineering time, duplicate work, inference usage, incremental service cost and marketplace delay were not independently metered. For Scout release verification, compare the five platform rows, missing API operations, asset blob IDs, source tags and evidence gaps before assigning new implementations. No Scout service changes in this release.
