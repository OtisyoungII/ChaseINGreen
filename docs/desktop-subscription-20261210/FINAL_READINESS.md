# Desktop and registration release readiness — December 10, 2026

Runtime sources remain Apple f65d4155b7b588e9a229e539ade0e07ae4498632 and backend 31e94d15e38de9952a901b9288f3cba3a45a9116. Follow-up commits contain qualification tests/documentation only.

## Native acceptance evidence
Current candidate executed on MacBook with existing authenticated session. Native full-screen entered using the actual full-screen window control, rather than treating Fill as full screen. Screenshots retained in this conversation.

| Screen/check | Standard | Half-screen | Native full-screen | Exact minimum |
|---|---|---|---|---|
| Users summary/table | PASS (prior current-candidate evidence) | PASS (prior current-candidate evidence) | Not completed; prior Fill evidence retained separately | Blocked |
| Admin/detail | Prior evidence retained | Not completed | Not completed | Blocked |
| Trade Home | Navigation verified | Not completed | PASS visible compact branding and readable controls | Blocked |
| Broker carousel | Prior evidence retained | Not completed | PASS centered cards, arrows and Aqua route | Blocked |
| Chart | Prior evidence retained | Not completed | PASS time zoom, scale 1.5, timestamp/OHLC and separated price labels | Blocked |
| Trading controls | New Trade navigation previously verified | Not completed | Aqua account selector inspected; no transaction | Blocked |

Full-screen chart showed actual available Yahoo ABTC 1h candle at 2026-12-04T17:30:00Z: O/H 4.71120024, L 4.63000011, C 4.63999987. Historical source evidence, not current broker executable pricing. Missing volume remained Unavailable; stale market context did not fabricate a grade. Market data remains stale and cannot qualify live execution.

Desktop automation could enter native full screen but could not restore a resizable window: native View full-screen and Window resize entries were disabled; shortcut attempts did not change state, coordinate access reported noWindowsAvailable while application remained running. This is an inspection limitation, not proven application crash. A normal quit/relaunch preserved authentication and restored the full-screen window. Do not mark minimum or remaining half-screen matrix passed. Required physical action: exit full-screen using the Mac's normal window control and leave a resizable window available, then finish matrix. No appearance redesign performed.

## Aqua qualification
Existing Aqua navigation works; Active selector currently offers accounts ending 320840 and 323285. Earlier pilot 317960 was not shown; no substitute selected or authorization changed. Correct current owner-designated account and fresh broker evidence are required for an execution acceptance test. No order preparation/submission or automation activation occurred. This does not establish working live execution.

## Signed iPhone candidate
- Artifact: /tmp/cig-registration-signed-ios/Build/Products/Debug-iphoneos/ChaseINGreen.app
- Source: f65d415; version 1.1, Debug build 2612.9.1. This is a local candidate, not the held App Store artifact despite the same build number.
- Executable SHA256: 242d42158856397d6327be7c89bb4b84af4200afece5ddfacf2f7f9c45f1218a
- codesign --verify --deep --strict passed.
- Application identity 525SRF9A35.com.APLDEVO.ChaseINGreen; provisioning includes connected iPhone 15 Pro, expires October 8, 2027.
- Installed phone remains 1.1 (2612.3.1), same bundle identifier. No installation performed.

After explicit owner approval, use existing in-place devicectl install, never uninstall/reset/sign out or delete keychain/container data. Abort if platform requests replacement requiring removal or signing identity conflicts. Preserve normal keychain/application identity; installation alone cannot prove token/server session survival. Verify existing login, account list, local settings and retained history immediately afterward. No deployment or trade approval is implied. Physical iPad unavailable.

## Identity and subscription qualification
Backend adds only nullable profile fields; exact subject remains account key. Existing security tests and previous 496 Swift tests retained. New backend preservation fixture plus lifecycle suite: 16 passed. It verifies account UUID/subject/alias/email/subscription references and all logged-trade fields survive profile capture. New registration fixtures retain available name/email and never merge equal-name/email subjects. Actual first-time production Apple consent has not been exercised.

Read-only production: 12 Apple accounts, 12 distinct UUIDs and subjects, zero nonempty aliases, one subscription-history account. No account mutation. Current profile columns absent; deployment requires approved migration.

At 07:00:49 EST Sandbox tester still active, verified 07:00:25, expires 11:26 EST, no admin override. Post-expiry check cannot be completed before the boundary. No new Apple purchase, forced refresh write, downgrade or entitlement edit. After boundary inspect latest verified evidence; if renewed, record renewed rather than forcing Free. If expired without other valid grant, verify effective Free and physical phone display. Backend persisted Apple evidence and client display remain separate acceptance gates.

## Decision and approvals
NO-GO for full release acceptance. Prepared for an explicitly approved local iPhone installation; backend migration/deployment requires separate approval after backup restore readiness. Minimum/residual desktop matrix, post-expiry observation and phone acceptance remain open. Full production migration runbook is in backend docs/admin-subscription-diagnostics-20261210/RELEASE_PROCEDURE.md. No migration, deployment, Apple submission, DNS, subscription, frozen AWS candidate or automation change performed.
