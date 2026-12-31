# EDO 0.19 — measured event opportunities and direct-return corner correction

This is the isolated event workstream, base `4d7d681` (remote `42b487d`), not a physical phone benchmark or the combined five-package release. All comparisons use Godot 4.8 actual headless rigid-body 6-minute matches at 60 physics ticks/s with the same five seeds (1415, 1425, 1435, 1445, 1455), existing one-athlete direction policy, same physical tuning and existing match completion/direction gate. All five baseline and all five final candidate games completed. Manual direction gate invalid count is zero for all ten.

## Diagnosis and implemented corrections

- The existing attacking support logic created a timed run target beyond the defender line then unconditionally clamped it behind the line. A single eligible non-manual striker now starts from a genuine onside gap, has a physically reachable short acceleration commitment, and uses a fixed point for a bounded interval. No forced pass and no altered referee snapshot or known-offside eligibility. The run resets with possession/restart; being beyond the line alone is not an offence.
- Existing safe ordinary wide outlet (9–26m) always keeps priority. An actual central carrier under the existing outlet pressure condition may choose a strictly clear, forward diagonal 26–34m alternative only when no existing viable ordinary outlet is available. Uses actual receiver space, interception risk and positive receipt-time margin; normal kick physics and completion unchanged.
- A pathological corner cycle remains possible when the defender directly clears a cross (without any intervening registered shot): old short-corner adaptation only recognized a blocked/saved **shot**. Now a real same-team/same-flank defending last touch exiting the goal line within the same 5.5 active-second recent corner context is sufficient for the existing optional short-corner fallback. Actual corner award, manual control, safe-lane rejection and ball physics remain unchanged. No artificial event quotas or synthetic whistles.

## Matched full-match results

| Actual aggregate over five games | Base 0.18 | Initial broad candidate (rejected) | Narrow accepted candidate |
|---|---:|---:|---:|
| Shots | 100 | 97 | 109 |
| Goals | 21 | 25 | 25 |
| Completed passes / attempts | 338/456 (74.12%) | 358/480 (74.58%) | 353/457 (77.24%) |
| Throws | 25 | 31 | 22 |
| Corners | 6 | 9 | 5 |
| Goal kicks | 4 | 5 | 3 |
| Offside calls (flags at release) | 0 (9) | 0 (6) | 0 (5) |
| Fouls | 13 | 16 | 13 |
| Yellow / red cards | 3 / 0 | 7 / 0 | 6 / 0 |
| Loose-ball share | 34.25% | 35.36% | 34.29% |
| Ball within 4m of touchline, share of active frames | 13.87% | 14.61% | 13.11% |
| Ball within 4.5m of goal line, share of active frames | 4.34% | 5.00% | 4.88% |
| Actual wide outlet releases | 65 | 91 | 86 |
| Actual 26–34m safe switch releases included above | 0 | 31 | 18 |
| Actual wide crosses | 48 | 46 | 36 |
| Actual defensive clearances | 20 | 23 | 18 |
| Actual boundary blocks | 23 | 25 | 18 |
| New timed depth-run starts / driven physics ticks | 0 / 0 | 0 / 0 | 8 / 344 |
| Timed-run actual near / beyond-line physics ticks | — | 0 / 0 | 0 / 0 |

Final isolated narrow per-seed shots, goals, completed/attempted passes, throws, corners, goal kicks, offside, fouls, yellow:
- 1415: 18, 4, 65/87, 6, 0, 0, 0, 1, 1.
- 1425: 24, 5, 70/90, 3, 1, 1, 0, 1, 0.
- 1435: 21, 6, 73/95, 4, 0, 1, 0, 3, 1.
- 1445: 24, 5, 73/91, 4, 1, 1, 0, 4, 3.
- 1455: 22, 5, 72/94, 5, 3, 0, 0, 4, 1.

The narrow source increases pass accuracy by 3.12 percentage points and shot volume by 9; all 9 historical seeded flow gates pass. Longer real switches are demonstrated in natural play and the timed-run capability in physical fixtures. Natural target frequencies (roughly 20 shots, 20 throws, 8 corners, 2–3 offsides, 14 fouls per simulated match) remain unmet except shots. Narrow candidate's throws/corners and touchline dwell actually fell slightly. The 8 timed-run commitments did not bring a runner within 2m of the defender line before the commitment ended in those matches. Do not present this as a completed natural-stat balance. Existing AI challenge audit on baseline: 38 standing and 6 sliding launches, 0 challenge fouls, 621 unsafe launch rejections; 10/13 actual fouls were rear impacts. No tackle/keeper thresholds changed in this workstream.

## Rejected broad candidate and proved root cause

The initial broad switch candidate `52b814e` failed unchanged historical MATCH_FLOW seed `-2090308372330762129`: 7,500 ticks, 89.8167 active seconds, controlled possession 2,099/7,500 = 27.99%, 4 shots, 12 completed passes, 20 corners. Same policy with diagnostics enabled gave exactly those outcomes. The trace showed the same red high corner delivery followed by blue #8's actual glancing boundary block, same flank, corner again (20 actual blocks, zero short variation). No registered shot occurred between repeated direct clearances.

A causal test changed **only** the old corner adaptation predicate on that same broad candidate, leaving all other source and inputs unchanged. The same seed then finished in 6,271 ticks / 90.0167 active seconds; controlled possession 3,227/6,271 = 51.46%, 6 shots, 20 completed passes, 2 actual corners and 2 physical boundary blocks. Exactly one actual safe short corner was selected at 57.25s. Gate passed. The broad switch candidate was nevertheless rejected in favor of the safer fallback-only alternative. Final narrow hard seed: 5,886 ticks, 90.0167s, 3,517/5,886 controlled (59.75%), 5 shots, 16 completed passes, 0 corners; all unchanged gates pass.

## Tests

- New `event_opportunities_019.gd`: 20/20 physical, including 28m switch receipt mirrored, blocked-switch rejection, safe ordinary outlet priority, actual onside start and physical near/beyond movement without a positional-only whistle, manual player and restart cleanup.
- New `corner_direct_return_019.gd`: 16/16 physical mirrored: actual initial corner, directly blocked pass, real second corner without any shot, actual short delivery and receipt. Existing corner adaptation 30/30.
- Final narrow source 9/9 historical exact pinned seeds (101, 202, 303, 505, 808, 8443555966804531989, -2090308372330762129, 1915830196031748777, 5955357395767669803) and 5/5 full matched reports with existing direction gate. No threshold changes; local wall-clock waits were extended only when concurrent processes saturated CPU, never changing simulation caps.

No new save format, online dependency, artificial statistic, or claim of phone FPS. All actual final combined-package results must be independently checked after integration.
