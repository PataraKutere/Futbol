# Natural match-event priority experiment

This work does not promise quotas. Every statistic comes from accepted physical
contacts, ball exits and the existing referee; no counter or collision radius
was relaxed. Ball physics and frozen balance, save schema and LAN are unchanged.

## Diagnosis
Prior 0.20 matched tests (five games, six active minutes each, 450 simulated
football minutes) recorded 127 wide attempts ending with control before the
wide zone, 90 controlled back into the interior, 41 interceptions, 27 shots,
32 unresolved attempts and only 16 recorded crossings in the attempt trace.
The trace's crossings are not a count of all restarts.

The wide-delivery routine already deferred a premature cross when the byline
path was physically attainable, but the carrier immediately fell through into
the ordinary distribution logic. It could discard that same evaluated route.
A second priority error let ordinary nearby support erase a committed, onside
depth-run target. In those prior matches 9 runs started, yet not one sampled
frame reached within 2m of the defensive line. Seven flagged kicks did not
lead to an offside offence. This is distinct from a missed whistle: a flagged
player must actually become involved. The legal pass filter and contact-time
referee snapshot remain intact.

Fouls: the existing five-match run recorded 10 genuine fouls, eight reckless
rear contacts, two illegal tackles, and 668 rejected unsafe tackle launches.
The latter counts repeated evaluations, not distinct incidents. A higher
foul target alone is not justification for letting defenders deliberately
take already predicted body-first tackles.

## Combined candidate: rejected

The paired five-match candidate landed at 19.0 shots, 78.29% pass accuracy,
2.6 throws, 0.6 corners, 0.2 offsides, 3.6 fouls and 1.2 yellow cards per
match. Baseline respectively 19.6, 77.78%, 2.4, 1.2, 0, 2.0 and 1.2.
Touchline proximity fell from 12.59% to 10.95%; corners halved. Although
there was one genuine intended-receiver offside and eight additional genuine
fouls, the combined candidate is rejected because of the wide regression.
The byline preemption is removed from the second experiment; committed-run
priority is evaluated alone.

## Combined candidate focused checks
Godot 4.8 headless, fixed 60 physics, real main.tscn:
- experimental combined priority fixture: 12/12 (available inside pass, actual drive and
  rolling ball near the byline in both directions; a pressured onside runner
  keeps its committed target, physically moves, and does not cause a whistle
  without involvement);
- `event_opportunities_019.gd`: 20/20;
- `byline_carry_020.gd`: 18/18;
- `rule_realism_018.gd`: 52/52;
- `ai_challenge_0150.gd`: 33/33;
- `actual_rear_impact_0152.gd`: 16/16;
- `tuning_lock.gd`: 33/33;
- `match_discipline.gd`: 35/35.

Physical POCO X6 Pro performance, real human play and Wi-Fi device interaction
are not measured by these headless matches.

## Run-only candidate: rejected; production baseline retained

The second candidate removed the extra byline-decision branch and retained only
committed-run priority and sprint intent. It repeated all five games. The
per-seed summaries and aggregate matched the combined trial exactly. Thus the
extra byline branch did not produce an observable difference in these five
games. The committed-run change improved access to the offside line (34
sampled near-line frames, previously zero) and one genuine intended pass
became an offside; however corner and width regressions remained.

| Per match (five 6-minute games) | Baseline | Combined | Run-only | Goal |
|---|---:|---:|---:|---:|
| Shots | 19.6 | 19.0 | 19.0 | ~20 |
| Pass completion | 77.78% | 78.29% | 78.29% | stable |
| Throws | 2.4 | 2.6 | 2.6 | ~20 |
| Corners | 1.2 | 0.6 | 0.6 | ~8 |
| Offsides | 0 | 0.2 | 0.2 | ~2–3 |
| Fouls | 2.0 | 3.6 | 3.6 | ~14 |
| Yellow cards | 1.2 | 1.2 | 1.2 | natural |
| Loose-ball time | 32.99% | 33.15% | 33.15% | stable |
| Touchline 4m occupancy | 12.59% | 10.95% | 10.95% | increase |

All fifteen matches completed and passed their existing manual-direction
gate. Seed and policy were unchanged. The run-only candidate passed its four
new focused assertions and 158 existing checks (event opportunities 20, byline
18, rules 52, discipline 35, tuning 33).

The original production source is retained. No frozen coefficients, rules,
save schema or thresholds changed. Next experiment should distinguish
individual attacking wide lanes from later unrelated possession changes,
not assume that improved total fouls justify reduced corners.

A non-gating observational fixture, `tests/event_priority_probe_next.gd`,
documents a real runner-priority conflict without asserting that the conflict
must remain. On retained baseline it observes `committed_run_retained=false`,
`run_frames=0`, peak depth 33.3803m. Three invariant checks passed (valid
onside commitment, no whistle without involvement, manual carrier not
moved). It does not make the unshipped experiment part of production.

Detailed matched summary: `docs/natural_event_priority_next_report.json`.
