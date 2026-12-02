# Directional intelligence recovery — December 2, 2026

## Decision

Local functional repair qualified; deployment and physical acceptance NOT authorized/completed. Predictive superiority is NOT established. The exact chronological BTCUSD/XAUUSD validation requested remains blocked by absence of a verified historical corpus with forward outcomes in the recovered local evidence. No public futures proxy was substituted for XAUUSD, no broker requests, production queries, research enrollment or memory qualification were run.

Separate `repair/directional-intelligence-20261202` branches preserve the IBKR recovery as ancestry: backend e9b9411, iOS e2a485d. Frozen a4e49a4/f621cd7 and production c51f06d are unchanged. The reported production revision is the last verified deployment from the prior assignment, not a new live deployment observation.

## Exact regression history

- Backend `8731cc200df383a07d37eff7da297b1a20a93a18` (June 26, “Require higher timeframe confirmation for entries”) added higher-frame confirmation. `2b1d00db` (July 4) contains the current score caps: unconfirmed dominant bull/bear score is limited to one. `_higher_timeframe_state` now also rejects adverse path pressure. These historical **entry** constraints remain untouched; removing them would change entry qualification rather than restore direction.
- Backend `7032aaa82e1d88ff71d25856ee5e6d238291086e` (November 23) added `directional_summary`. Its `supported` requires causal evidence AND fresh quote AND open venue AND structural/pressure agreement. Any opposition becomes `wait`; Pre-Trade converted that to `sideways`. Thus a pullback or closed session could erase otherwise valid trend information.
- Backend `b930120b` later added a shared structural snapshot that already preserves a thesis during setup opposition and quote-level challenges. The recovery reuses this implementation and existing primary-frame mechanics, not a new indicator-weighting engine. Higher-frame disagreement now retains the available primary structural frame at weak strength/under pressure, with explicit disagreement. Truly balanced higher frames remain mixed. Entry-blocking behavior remains separate.
- iOS `5f4d5fde` (November 4) made `allowsAuthoritativeDirection` depend on `tradeReadiness == ready`, suppressing directional emphasis when entry was not ready. Neither card decoded the existing `direction_evidence` payload. This is now decoded independently; legacy responses retain their existing fallback behavior.
- iOS `987cd9e` (June 20) made the pre-trade decision primary. This historical presentation choice amplified WAIT prominence; this repair adds the structural arrow to the existing card without replacing the workspace.
- December 1 unavailable/nullable-grade repairs are legitimate integrity safeguards, preserved. Missing or stale data must not regain a fabricated low grade or choppy label.

These source attributions identify reproducible mechanisms, not proof of which historical installed build the owner remembers. No claim that the older algorithm had superior market accuracy.

## Correction and boundaries

`directional_summary` reuses existing closed-frame structural evidence and quote provenance. UP/DOWN survives an imperfect setup, lower-frame opposition and a closed venue when the analytical evidence is still current. SIDEWAYS is reserved for balanced structure; unknown evidence renders UNAVAILABLE. Strength is a qualitative structural-agreement label, never a calibrated probability.

`entry_alignment_eligible` preserves the previous alignment/session gate. Pre-Trade continues to enforce it independently. No entry grade threshold, execution authorization, rate limit, account scope, risk requirement, source clock, confirmation, reconciliation or automated-trading gate was relaxed.

The existing shared snapshot now retains H4 direction through H1 disagreement (weak/under pressure) rather than asserting a flat range. H1 may be primary when H4 is genuinely mixed; lower micro frames do not alone define the higher-frame thesis. Countertrend/provisional/future/stale evidence is not promoted into confirmed entries. Both opportunity and embedded Pre-Trade use existing acquisition, with no additional network reads, cache or worker.

Existing level/indicator/reasoning sections remain. Pre-Trade explains structural strength, current pressure, entry readiness and confirmed-boundary reassessment. Boundaries come only from existing closed structural highs/lows; a tick crossing is not a confirmed reversal. Gold retains its existing causal summary without the added advanced boundary list or numeric invalidation; Secret/Admin retain existing advanced scope. Free access gates and nullable-grade legacy/new contracts remain unchanged.

`:18`/`:38`, first-pullback performance and avoidance of one-minute fakeouts are **unvalidated research hypotheses**. No clock-based signal, quota, new entry rule or synthetic confidence was introduced. Measured forward performance and timing remain pending; no automatic model tuning occurred.

## Identical-input comparison

Reproduce from repository root: run `docs/directional-recovery-20261202/compare.py` with the existing Python environment, `PYTHONPATH=.`, dotenv disabled and disposable SQLite URL. The script performs no network/provider/database operations. It extracts the actual historical `_score_structure` before 8731cc2 and actual production `directional_summary` using Git; it does not approximate those functions. The historical comparison is the **session directional scoring component**, not a full historical engine replay.

27 exhaustive synthetic H4/H1/M15 combinations for each of BTCUSD, XAUUSD and EURUSD, using the same synthetic values and timestamps:

| Projection | UP | DOWN | SIDEWAYS | Directional WAIT |
|---|---:|---:|---:|---:|
| Historical session score component | 9 | 9 | 9 | 0 |
| Production summary c51f06d | 2 | 2 | 0 | 23 |
| Corrected structural projection | 12 | 12 | 3 | 0 |

Entry-alignment eligibility stays **4 eligible / 23 blocked**, exactly equal to production's former directional gate. These deliberately exhaustive combinations are not sampled market frequencies and have no predictive interpretation. No bullish/bearish quota was applied. Validating unavailable cases separately is essential; zero WAIT in this table does not mean zero unavailable or that every observation offers an entry.

`comparison.json` records every input/output and assertion. Forward-horizon accuracy, missed opportunities, false signals, timeliness, MFE/MAE and trend/range/volatile outcome stratification are **not measured**. No complete chronological dataset was recovered; the discovered November 3 get-candles artifact contains documentation metadata, not a candle corpus. Razer research is separate and was not accessed. Do not call a synthetic contract correction a historical profitability improvement.

Before release acceptance, use timestamped, source-identified, closed BTCUSD and exact XAUUSD candles with sufficient warmup and future outcomes. Preserve instrument/venue, split chronologically before tuning, form every feature only from candles closed at the assessment timestamp, and evaluate fixed 15m/1h/4h horizons with spread/cost limitations explicit. Report non-overlapping and overlapping samples separately; label all uncalibrated statistics. Validate :18/:38 on held-out dates against matched controls, rather than adopting them as trading rules.

## Tests and build

- Backend focused semantic, causal frame, score availability, opportunity, entitlement and wire compatibility tests: 474 passed (2.38 seconds).
- Swift complete package suite: 467 executed, one skipped, zero failures.
- Recovery Xcode project, ChaseINGreen scheme, Debug generic iOS destination: BUILD SUCCEEDED; no compiler error. AppIntents metadata warning remains. No device installation or physical acceptance.
- Regression tests explicitly cover bullish/bearish direction under entry block, secondary and higher-frame disagreement, balanced structure, missing/stale/NaN price, session closure, future candles, no execution authority, and Gold advanced-level filtering.
- Existing execution and account-isolation policies were not edited. Full broker transaction qualification and physical testing were not repeated.

## Preview and physical acceptance

[Contract preview](preview.svg) uses synthetic scenarios, not an actual installed screen or market recommendation. Production UI changes are confined to the existing Pre-Trade and Trade Opportunity cards and their models/presentation policy.

After separate release/install approval:
1. On a valid account/instrument open both existing cards on the same evidence generation. Verify prominent UP/DOWN, timestamp/evidence and separate entry readiness; do not submit trades.
2. Inspect a countertrend pullback: direction must remain supported with weaker strength/current pressure and no invented entry authorization.
3. Inspect genuine balance and unavailable/rate-limited/stale states. They must not share the same meaning or display fabricated grades/levels.
4. Confirm account and chart/timeframe context survives navigation. Gold cannot gain advanced levels; Free remains gated; Secret/Admin retain existing details.
5. Verify observed boundaries and reasons against the chart. Physical usefulness, layout, real market accuracy and owner acceptance remain OPEN.

No deployment, installation, grant, copying, automation or broker transaction occurred.
