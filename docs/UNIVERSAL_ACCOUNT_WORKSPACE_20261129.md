# Universal account workspace repair — 2026-11-29

## Evidence and limits
Production read-only account/connection/snapshot queries were reviewed. No provider mutation, production deployment, migration, TestFlight upload or Razer investigation was performed. Screenshot amounts in the mission are reference evidence, not imported broker truth.

### Aqua
53 owner records: 40 ignored historical records and 13 active records. Five active legacy records (208717, 260399, 260423, 271498, 271499) lack official binding provenance; they are unresolved, not proven fake/duplicate. Eight distinct bound native accounts share connection b79f2a4d-34dc-5475-a32a-6f4eee5d07c4. Revoked: 304174, 313349, 313473, 315248. Nonrevoked identity-verified: 313348, 317960, 317961, 317962. Names and equal balances do not establish duplicates.

317960 maps to canonical account de2e3420-a3c2-5253-aa05-51b3eaf4a94a. Binding at 2026-11-29 07:20 UTC retained successful account/platform/summary/positions/pending reads, but the binding path stores identity/capability rather than normalized balance/position/history truth. Canonical balance/equity are unavailable; no owner-scoped logged trades for this account were retained. The observer remains scoped to 313349 and REAUTH_OR_RECONCILE_REQUIRED. Binding success does not activate observation. The referenced $9,978.79 and four BTC closures totaling -$21.21 are not API-confirmed by this audit. Account-specific observation/ingestion requires a separately scoped repair; no activation was performed.

### Kraken
Personal (Kraken Purse) connection 6008e8f0-66a1-4a2a-b4d3-177235afbd53 and Business 5b445752-93b6-4cde-b35a-62df1c98da28 have independently keyed snapshots. Latest audited receipt times: Personal 2026-11-28 01:38:41 UTC; Business 2026-11-29 07:38:59 UTC. Both report USD and matching tiny BABY/BTC/SOL holdings plus USD 20 and residual USDT; price-dependent valuations differ. Matching quantities do not prove a shared native account. Business lacks credential identity evidence sufficient to resolve that question. No merging, reconnecting or credential inspection occurred.

### IBKR
Existing Mac Individual worker observations were current through 08:39 UTC during this audit. U21161141 and U21665747 remain separate. Prior verified observations: 1141 IBKR 0.4 / GAU 20, equity 507.02, cash 435.28; 5747 SKM 0.9 / GAU 50, equity 195.87, cash 70.81. These are timestamped observations, not perpetual live claims. Business/Razer remains outside scope.

## Root causes and bounded implementation
Backend previously labeled any account lacking a recognized Kraken connection as manual. Additive response metadata now distinguishes manual, verified Aqua binding, unavailable binding and unresolved legacy records. Verified dedup identity uses owner/platform/native account, never display name or balances. No schema change.

Batcave retains existing navigation with Active/Archived/All filters, authorized archive/restore using participation endpoints, arbitrary owner-scoped device-local groups, and existing gated server aliases. Passed challenges are not automatically hidden; execution eligibility is unchanged. Only supplied metrics are shown; unknown data is not zero. Technical diagnostics remain Secret/Admin. Normalized cards remain shared; account-scoped history never falls back silently to all accounts. Chart instrument/timeframe selection is maintained per account within the room; owner changes clear context. Existing normalized open-position visibility is retained rather than suppressed by account archiving.

Groups are explicitly local to this device and owner, not cross-device server aliases. Production lacks the display_name schema dependency: nickname editing remains gated. Backend deployment and safe alias migration remain separate dependencies. No fake nickname persistence.

## Verification
86 focused backend tests passed (account workspace, aliases, participation, IBKR presentation, identity surgery); three existing datetime warnings. Manual fixture corrected to declare its actual manual provenance. 28 focused iOS tests passed (workspace policy, roles, identity, freshness, aliases and accepted valuation). Exact staged-source generic-device Debug build passed. Tests cover arbitrary multiple accounts, owner-isolated groups, verified dedup, distinct IDs, stale data and passed/archived/manual policies. No physical acceptance or production end-to-end claim is made.

## Release boundary
Commit/push only. No deployment, migration, TestFlight upload, credential changes, broker orders or execution changes. Existing unrelated work remains unstaged.
