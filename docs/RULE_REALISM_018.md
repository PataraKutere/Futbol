# EDO 0.18.0: rule correctness and repeated corner recovery (isolated workstream)

Baseline: 0.17.0 remote `b29ec66` (identical local tree). Godot 4.8 actual rigid-body headless matches, 60 physics ticks/second, 6-minute active game mode, one scripted direction-test player. The same seeds, player policy, physical tuning and unchanged full-match completion/direction gate were used throughout. Not a human or physical-phone benchmark.

## Verified source corrections

1. If a diagonal ball crosses the whole-ball goal and touchline planes during one solver tick, classify the earlier plane on the **observed physical segment**. Reset the sample on teleports/restarts/resume and reject discontinuous samples. Real crossing, opposing last touch, and restart award remain authoritative.
2. An actual offside foot receiving contact now whistles **before** a successful pass statistic or control impulse. An actual descending chest/thigh contact whistles before cushioning; immediate header/volley checks use the same contact hook. Position alone is not penalized, and direct corner/throw/goal-kick exemptions remain. Reset clears prior flags; existing saved flagged slots are restored afterwards.
3. In seed 1425, 0.17's fixed identical central corner delivery repeatedly produced reception by #7, the same physically blocked shot, and the same corner. A real previous AI corner followed by a blocked/saved shot and then another same-team/same-flank physical corner within 5.5 active seconds now prepares one nearby legal short outlet. Use ordinary pressure/route risk and the actual receiver position to select the pass; if the route is unsafe, keep ordinary delivery. First corner, manual controls, kick physics, opponent restart exclusions and event scoring are unchanged. Optional pending receiver slot is saved for a suspended corner and cleanly absent on legacy saves.

## Paired actual match data: four common completed games

All four common valid 6-minute runs (`1415,1435,1445,1455`) are **exactly identical** for score, shots, pass attempts/completions, possession frames and restarts from 0.17 → corrected rules → adaptive-corner source. They each complete and pass the existing direction-test gate (normal and through >0; invalid=0). No fake event counters; adaptive short option was not activated in these four.

| Four-game aggregate | 0.17 | 0.18 isolated rule/corner source |
|---|---:|---:|
| Shots | 86 | 86 |
| Goals | 25 | 25 |
| Successful passes | 265/344 (77.03%) | 265/344 (77.03%) |
| Throws | 16 | 16 |
| Corners | 6 | 6 |
| Goal kicks | 2 | 2 |
| Offside calls | 0 | 0 |
| Fouls | 9 | 9 |
| Yellow / red cards | 2 / 0 | 2 / 0 |
| Loose-ball frames | 28,608/86,404 (33.11%) | 28,608/86,404 (33.11%) |
| Valid report count | 4/4 | 4/4 |

Per-seed shots, goals, passes complete/attempted, throws, corners, fouls, yellow:
- 1415: 22, 7, 67/89, 4, 2, 2, 0.
- 1435: 22, 6, 69/94, 6, 2, 2, 0.
- 1445: 23, 5, 64/78, 3, 1, 4, 1.
- 1455: 19, 7, 65/83, 3, 1, 1, 1.

## Fifth seed 1425: incomplete baseline, recovered candidate

This is **not** a matched pair of completed games. The baseline reached the existing 38,880-frame cap at 283.65 of 360 active seconds and had 66 corners from the pathological repeated corner loop. It failed the pre-existing completion and manual-direction gate. The rule-only candidate exactly reproduces this failure. No denominator normalization or removal of those 66 genuinely awarded corners is done.

| Seed 1425 | 0.17 (incomplete) | adaptive-corner source (complete) |
|---|---:|---:|
| Active clock / ticks | 283.65s / 38,880 | 363.53s / 24,199 |
| Final score | 2–0 | 3–1 |
| Shots | 76 | 24 |
| Successful passes | 97/103 (94.17%) | 81/107 (75.70%) |
| Throws | 0 | 8 |
| Corners | 66 | 4 |
| Goal kicks | 0 | 1 |
| Offsides | 0 | 0 |
| Fouls | 3 | 4 |
| Yellow / red cards | 1 / 0 | 1 / 0 |
| Loose-ball rate | 59.89% | 35.34% |
| Actual selected short-corner restarts | 0 | 1 |
| Manual direction gate normal/through/kickoff/invalid | 2/0/0/0 (FAIL) | 4/3/1/0 (PASS) |

All five final isolated-source runs complete and pass direction gate. Across those five complete matches: 110 shots (22/match), 29 goals, 346/451 passes (76.72%), 24 throws (4.8/match), 10 corners (2/match), 3 goal kicks, 0 offsides, 13 fouls (2.6/match), 3 yellow and 0 red cards. The frequency targets (roughly 20 throws, 8 corners, 2–3 offsides, 14 fouls per full simulated match) therefore **remain open**; rule accuracy and pathological loop recovery are verified, not universal event balance.

## Tests and constraints

- New physical rule tests 52/52, corner adaptation including actual resume + legacy save 30/30.
- Existing match diagnostics 17/17: illegal completion is now rejected and separate legal pass evidence retained. Existing gameplay 50/50, actual passing matrix 276/276, live match 32 checks with zero failures, receive-space 6/6. Their legal passing fixtures now place two defenders goal-side but away from the physical pass route; previous physics/counter assertions and all quality thresholds remain intact.
- Post-corner focused: boundary balance 14/14, priority 28/28, trace 30/30, discipline 35/35, duration 30/30, AI restart 21/21, set piece physics 15/15, set piece runs 13/13, rule realism 52/52. Other rule-source regressions: actual rear impact 16/16, aerial 15/15, ground keeper 198/198, live ground passes 112/112, pass direction 135/135.
- No change to frozen tuning, card thresholds, ball magnetism, event counts, career progression, or physical handset performance claims. This report describes the isolated workstream, not final combined package performance.
