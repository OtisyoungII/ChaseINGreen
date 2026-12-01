# Manual management compiler regression — December 1, 2026

Status: canonical physical-device Debug compilation PASS; no installation performed.

The before-build reproduced the reported type-check timeout at ManualPositionManagementView.swift:112:36. The newly added review-disabled expression used `selectedTarget?.id` inside `if let selectedTarget`, where the target was already nonoptional. The large enclosing SwiftUI result builder reported the failure at its heading instead of giving a useful diagnostic for that invalid reference. The prior build before the guard was added had succeeded.

The repair uses the explicitly typed target, extracts the selected-operation, permission and input sections into ViewBuilder helpers, and computes authorization and review-disabled predicates in Bool helpers. Existing bindings, action handlers, exact account/position identity, reconciliation and safety guards remain intact. The immediate repair changes only ManualPositionManagementView.swift; its other pending reliability edits were preserved.

Pre-edit file snapshot: /tmp/ManualPositionManagementView-before-compiler-fix-20261201.swift (SHA256 d33eb850fea64b339ce0333a1f7d7504fda93bc3bbe0938acfa83532bf70025e). This distinguishes the compiler repair from preceding uncommitted work.

Validation:
- Canonical /Users/otisyoung/Documents/ChaseINGreen/ChaseINGreen.xcodeproj; ChaseINGreen scheme; Debug; physical iPhone 15 Pro destination 00008130-000158A20109001C: BUILD SUCCEEDED, zero compiler errors.
- One tooling warning: App Intents metadata extraction skipped because the target has no AppIntents.framework dependency.
- Swift package filter Manual|Protection|TradeQuantity|CopyTrader: 58 tests, zero failures.
- git diff --check passed.
- Complete before/after build and regression logs are retained alongside this report.

This establishes compilation, not physical acceptance or broker execution qualification. No deployment, installation, policy change or broker transaction occurred for this repair.
