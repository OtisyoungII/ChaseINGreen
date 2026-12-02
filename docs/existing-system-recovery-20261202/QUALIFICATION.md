# Qualification receipt — December 2, 2026

Backend source commit: `16994bc0941ce9bb5c5b360fbf9317064a184d39`.
iOS source commit: `b2f6be6ea4f2c9a90d8edda35cade38fe0799caa`.
Branch in both repositories: `repair/existing-system-recovery-20261202`.

- Backend: **151 passed**, 4.14 seconds. One existing synthetic IBKR Pydantic datetime serialization warning. Tests: existing_system_recovery, current_evidence_provenance, trade_alert_market_data, alert_position_authority, broker_context, robinhood_readonly, robinhood_roster_binding. Synthetic/in-memory only.
- Negative untouched IBKR baseline: **3 failed, 57 passed**. Preserved log; stale test doubles reconciled to the existing runtime contract, not production behavior changed to satisfy tests.
- Swift: **468 tests, 1 skipped, 0 failures**; 1.425 seconds final test execution, excluding compilation. Includes three new static source-wiring guards.
- Debug: **BUILD SUCCEEDED**, zero compiler errors, one AppIntents metadata-extraction warning (no AppIntents dependency). Scheme ChaseINGreen, Debug, generic physical iOS arm64 target; recovery checkout, not a substituted canonical source. No installation.
- Physical acceptance: **OPEN**. No OS notification sent or delivered during qualification.
- Live provider/runtime and deployment: **NOT performed**. No broker mutation, worker startup/config change, grant change, production database connection or deployment.

The original MACD calculations are exercised through canonical closed bars → quote attachment → historical alert technical consumer; original ±12/±5 weights are asserted, not a new directional score. Stale/provisional/missing input cannot trigger public proxy fallback for broker accounts. Robinhood router test uses encrypted synthetic credentials and disposable storage, with unrelated first product and exact held BTC pair. Account-context Swift checks are source-level, not a claim of on-device response correctness.

Commands:
```sh
env -i PATH=/usr/bin:/bin HOME=/tmp PYTHON_DOTENV_DISABLED=1 DATABASE_URL=sqlite:///:memory: /Users/otisyoung/PythonProject/ChaseINGreen/.venv/bin/python -m pytest -q test_existing_system_recovery.py test_current_evidence_provenance.py test_trade_alert_market_data.py test_alert_position_authority.py test_broker_context.py test_robinhood_readonly.py test_robinhood_roster_binding.py
swift test
xcodebuild -project ChaseINGreen.xcodeproj -scheme ChaseINGreen -configuration Debug -destination 'generic/platform=iOS' -derivedDataPath /tmp/chase-system-recovery-build build
```

Complete logs remain at paths and hashes in EVIDENCE_MANIFEST.json; negative and final backend logs are preserved here. Source and test changes:

- /Users/otisyoung/.codex/worktrees/system-recovery-backend/ChaseINGreen/app/routers/robinhood_readonly.py
- /Users/otisyoung/.codex/worktrees/system-recovery-backend/ChaseINGreen/app/services/broker_context_service.py
- /Users/otisyoung/.codex/worktrees/system-recovery-backend/ChaseINGreen/app/services/canonical_timeframe_service.py
- /Users/otisyoung/.codex/worktrees/system-recovery-backend/ChaseINGreen/app/services/technical_indicators.py
- /Users/otisyoung/.codex/worktrees/system-recovery-backend/ChaseINGreen/test_alert_position_authority.py
- /Users/otisyoung/.codex/worktrees/system-recovery-backend/ChaseINGreen/test_broker_context.py
- /Users/otisyoung/.codex/worktrees/system-recovery-backend/ChaseINGreen/test_existing_system_recovery.py
- /Users/otisyoung/.codex/worktrees/system-recovery-backend/ChaseINGreen/test_robinhood_readonly.py
- /Users/otisyoung/.codex/worktrees/system-recovery-ios/ChaseINGreen/AuthorizationTests/ExistingSystemWiringTests.swift
- /Users/otisyoung/.codex/worktrees/system-recovery-ios/ChaseINGreen/ChaseINGreen/Views/DashboardView.swift
