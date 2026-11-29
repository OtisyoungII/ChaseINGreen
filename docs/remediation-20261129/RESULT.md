# Bounded remediation — 2026-11-29

Local only. No installation, deployment, database mutation, enrollment, paid infrastructure or execution activation.

## Preservation and branches

Audit baseline 78733b7. Approved Aqua candidate e2b36fb unchanged. Original canonical backend 812edac and iOS6653744 retained with their dirty work. Pre-edit file copies, tracked patches and SHA256 manifests are at `/Users/otisyoung/Documents/Codex/chase-remediation-preservation-20261129` (68 iOS files, 283 backend files; generated .build excluded). No reset/stash/merge. Canonical backend branch repair/resource-containment-20261129; independently testable resource candidate branch repair/resource-containment-candidate-20261129 on the existing approved checkout. iOS branch repair/feature-continuity-20261129.

## Track A implemented

- Recover existing research_memory, adapter, events, local ledger, learning, worker/probe and policy documentation from reviewed production/Aqua implementation into canonical backend. Add the missing tiered archive dispatch and Lab archive hooks without replacing newer local market-decision/management logic.
- Yahoo expiration pruning runs under existing lock during lookup, only beyond600s last-good horizon. Negative entries expire at300s. Singleflight waiters no longer label stale cache as fresh. No new timer/worker/provider request loop.
- Research transaction staging bounded to4MiB serialized aggregate (and128 keys); invalid optional payload drops without disrupting customer transaction. Working-set pending transaction capped at existing32MiB, expired retained items physically removed on lookup. No SQL fallback.
- Identical normalized/comparison payload removed before new observation persistence; existing reducer fallback preserved, distinct comparison retained. No old rows touched. This reduces duplicate bytes, not the number of non-Aqua observation events: append-rate containment remains open pending material/current policy and concurrency validation.
- Existing running_owners requires explicit RUNNING control plus non-banned Admin identity. Credentials alone do not enroll. Existing public collector is bounded and reuses worker; no account enrolled. Razer offline/restart/retention fixtures pass; physical WD drive verification remains pending. No actual Razer process changed.

## Measured evidence

42 cached Yahoo resolutions,8400 retained candles: expired graph20,132,860bytes ->480,902bytes after an actual new lookup;42entries->1. RSS165,969,920->153,403,392bytes.100s degraded last-good retained. Sockets blocked, synthetic pandas fixture, no production extrapolation. Idle expired cache remains until next lookup; there is deliberately no new cleanup worker.

Canonical local tests:70 storage/Lab cases passed before added invalid-payload case;44 observation/lifecycle passed,1skipped,1deselected. Clean candidate extended suite:103passed,1skipped,2failures. Both failures reproduce with baseline pipeline loaded: admin intent endpoint fixture and MatchTrader worker fixture expecting one row despite material+checkpoint records. No attempt to change unrelated behavior to silence these. Final focused clean-candidate suite:71 passed. Results recorded in test-results.txt.

## Track B implemented

Recovered and tracked existing decision replay models/player/timeline/chart overlay and tests. Pre-edit EpisodeReplay.swift, AdminEpisodeReplayView.swift and RecordedDecisionTimeline.swift exactly match9cfc601. Chart evidence/chart view have later local changes; preserved and tested rather than replaced. No invented candles or real fills.

Visible route: Broker Room → Workstation destinations → Decision Replay · recorded shadow episodes → Episode History → Replay. Only existing EpisodeReplayAccess (Admin, not banned) can open this backend-admin-only path. Additional explicit links expose Observer & system diagnostics and existing People/Research home. Universal labeled All Positions · Universal. Account-scoped Recorded trades → Journal & Calendar added to broker surface. These links do not authorize execution.

Replay fetches reset/reject delayed results on session-generation changes. Playback timer exists only while active and playing; paused screen no longer wakes10Hz. Background/disappear pauses. Room preserves accepted dimensions and carousel, but gains vertical scrolling in short landscape containers instead of clipping the bottom. Expanded surface keeps existing scroll ownership. No global orientation lock.

20 focused Swift tests executed,1optional retained-production-excerpt test skipped,0failures. Canonical iPhone Debug build succeeded after final edits. No installation or physical result inferred. The build includes preserved working-tree edits; it is not a distribution artifact.

## Concrete remaining gaps

Gold personal historical Trade Playback: no recoverable implementation or customer replay endpoint found in inspected current source/history. Existing admin replay explicitly represents RECORDED_SHADOW. Do not open it to Gold/Secret or relabel it as real execution playback. Calendar/history now visibly reachable, but is not a playback implementation. Existing Secret systems retain current authorization; Admin-only routes remain Admin-only.

My System exact prior semantics remain unverified; System diagnostics is exposed under its actual name. People/research usability, replay controls and landscape behavior require owner physical acceptance. No issue closed based on model tests.

Canonical backend carries many pre-existing untracked Lab/execution dependencies. Restore hooks are integrated locally; independently testable resource candidate retains the full already-approved production-derived dependency graph. Do not deploy the older canonical branch or implicitly include unrelated dirty work. Physical Razer health and production448MiB budget remain unproven.

## Exact physical acceptance sequence (installation requires separate approval)

1. After approved in-place install, open Trade Home → Broker Room; rotate three brokers, select account, expand, scroll, return. Same provider/account stays selected.
2. Rotate portrait→landscape→portrait in room and expanded chart. Reach arrows, account controls and bottom content; no clipped controls or reset. Capture request counts and memory alongside gestures before claiming no duplicate work.
3. Open Workstation destinations → All Positions · Universal; verify provider/account labels and return context.
4. Admin: Decision Replay → retained episode. Play/Pause/Step/speed/reset; background while playing and return paused. Verify historical markers/inspector, missing candles label, no future evidence, no broker controls.
5. Switch owner/logout during loading; previous episode must clear and late response must not appear. Gold/Free/Secret without Admin must not see or fetch Admin replay.
6. Open Observer & system diagnostics, then People/Research links under authorized Admin. Confirm destinations are usable, not merely rendered.
7. Gold: account-specific Recorded trades → Journal & Calendar. Confirm owner/account isolation. Historical playback remains explicitly unavailable; do not count this as playback acceptance.

Stop for physical acceptance. Preserve execution permissions; no live action needed.
