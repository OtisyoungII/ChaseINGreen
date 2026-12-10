# Desktop identity and evidence correction — December 10, 2026

Base Apple d4485d4 + evidence 171323b; backend 33ca588. No deployment, entitlement mutation, account merge, purchase, broker operation, Apple upload or automation activation.

## Corrected source
- Mac root selects an app-local dark appearance and gold tint, leaving system and mobile appearance unchanged. Semantic native text/controls remain readable against black/navy/gold surfaces.
- Pattern presentation explicitly rejects missing/unavailable/insufficient/unknown evidence and conflicting evidence as authoritative. The provider's volume_evidence_unavailable sentinel cannot inherit confirmed/closed messaging even if the surrounding DTO says available. No prices/candles are fabricated.
- Price labels receive deterministic vertical separation; source price lines remain at exact prices. Time zoom, vertical scale and source-candle inspection retain their implementation.
- Admin identities use trimmed alias, then email, then a stable CIG reference derived from the local account UUID. Raw provider subjects are no longer the default detail heading. Private-relay email is identified as available email. Existing alias editing/confirmation/audit behavior retained; no aliases saved in production.
- Mac Users overview reports loaded accounts, Free/Gold access, primary provider counts, grants, restrictions and available activity/subscription-source counts. Missing source/activity stays unavailable. Production Apple is labeled recorded evidence, not realized revenue. Historical registrations are visible in the inspector; a time-window registration aggregate remains unfinished.
- Backend UserInfo enrichment now requires exact subject agreement with the already verified JWT. No email/name-based account linking is introduced.

## Read-only identity findings
Production aggregate: 53 accounts: 12 apple subjects (11 missing emails, all aliases absent, one private-relay email), 34 Google subjects (six missing emails), seven Auth0 database subjects. Authenticated Auth0 Users filtered to Apple independently shows empty name/email for sampled records. The first inspected empty profile has one login, no name/email fields, empty user_metadata and a stable Apple identity. No name recoverable from that record. This does not establish why the initial Apple payload lacked fields; historical first-authorization payload is unavailable.

ContentView requests openid profile email offline_access. Backend enriches missing email via UserInfo; sync_current_user preserves existing email on empty incoming values and uses exact unique Auth0 subject. Name is not persisted in AppUser; administrative alias is separate. Auth0 tenant profile recovery/backfill is NOT performed. Full name capture requires an explicit provenance-bearing profile field and reviewed schema rollout; alias must not be silently repurposed or overwritten. Existing uniqueness prevents duplicate identical subjects; separate provider subjects are not merged by email.

Official references: https://developer.apple.com/documentation/signinwithapplerestapi/request-an-authorization-to-the-sign-in-with-apple-server. and https://support.auth0.com/center/s/article/Apple-connection-first-name-and-last-name-missing-for-some-users . Apple returns the name-bearing user object only on first authorization. No consent reset, deletion or sign-out workaround attempted.

## Qualification and physical evidence
Swift package: 495 tests, one skipped, zero failures. Backend access/diagnostics suite: 23 passed, one existing datetime warning. Initial backend run exposed an old test fixture missing the newly required audit table; fixture now registers ProductEvent before creating its disposable SQLite schema. Production audit behavior was not disabled.

Native screenshots in tool transcript show black/gold Users overview, native searchable table, stable CIG reference, provider, Free state, inspector and available alias control. Search by CIG reference found exactly one displayed record. No Save used. Standard window was approximately 900x495 logical points. Edge-drag minimum resize did not change size: minimum acceptance remains open, not passed.

Native chart screenshot shows unavailable volume in orange with no confirmation while other confirmed observations remain green. Current price and nearby analytic labels are separated at scale 1.5; exact loaded closed Yahoo candle at 2026-12-04T20:30:00Z remains inspectable (O 4.66209984 H 4.8499999 L 4.66209984 C 4.73999977). This is analytical historical data, not live broker execution evidence. Full minimum/half/full-screen matrix on this final correction and physical iPhone/iPad acceptance remain open. No physical iPad available; no new phone installation.

## Remaining gates
Backend diagnostics and subject-validation release requires separate production approval. Full Apple initial-profile capture/root cause remains partly external: inspected Auth0 records already lack fields and original authorization evidence is absent. No broad customer restoration justified. Native minimum/full-screen and mobile physical acceptance must finish before a complete acceptance claim. Manual Aqua and all existing execution guards preserved; no new live execution acceptance asserted.
