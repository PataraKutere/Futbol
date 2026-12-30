# Çizgi ihlali gözlem izi (diagnostics only)

Only `diagnostics_enabled` tests/reports create the `BoundaryTrace` object. No
random draws, movement, ball forces, score, AI decisions, or restart awards
come from this observer. Normal phone gameplay has no trail allocations.

Each official `boundary()` award (`Taç`, `Aut`, `Korner`, and separately
`GOL`) records actual position, measured velocity, last touch, awarded team,
line and signed side; its `trail` contains the preceding **3 active-play
simulation seconds** (not displayed football minutes or real wall seconds).
Positions/velocities are sampled every 0.25 s; accepted kicks, actual
receiver interceptions, physical blocks/deflections and saves are event
rows. `requested_v` is the accepted impulse input, not a measured post-step
velocity. A reset clears the rolling trail so a previous restart cannot
explain a new ball's path. The crossing observation is made before reset.

A wide attempt starts only from an accepted pass with a geometrically wide
target or origin, an accepted lateral outlet/cross/clearance, or measured
outward ball movement within the wide band. This is an **observed episode,
not a claim that the player intended to force a restart**. One active episode
is tracked; another free approach must leave the hysteresis band first, or
a new accepted wide pass supplies independent evidence.

| End reason | Required observed evidence |
|---|---|
| crossing / goal | Existing rules actually award the boundary event |
| intercepted | Existing opposing receiver-control branch actually counts the interception |
| shot | A new physical shot passes the existing kick gate |
| stopped_or_slowed | Free ground ball at/below 0.80 m/s planar speed for at least 0.40 sim seconds |
| controlled_back_in | Ball was observed in wide band then is controlled within interior hysteresis band |
| controlled_before_wide | Wide-target pass was controlled inside before it entered the wide band |
| unresolved | Reset, whistle, match end or 8-second limit with no classified ending |

Trace summaries do not assert probabilistic or exclusive cause. The
specific logged terminating observation is the reason label. A failed kick
gate contributes no accepted kick, and a near-line sample never counts an
exit. Counters cover all observed events; bounded histories keep at most
24 recent exit records and 24 attempt records, each sharing its own
maximum 40-entry/3-second snapshot and explicitly reporting dropped
records. `tools/summarize_match_report.py` aggregates trace totals when
present while remaining compatible with old rows.

## 0.12.21 integrated replay evidence
Same seed 1415, actual 4/6/8-minute full matches, duration statistics before/after trace/animation integration identical in every existing field. Raw reports include the bounded three-second history: [4 min](traces/01221_seed1415_4m.json), [6 min](traces/01221_seed1415_6m.json), [8 min](traces/01221_seed1415_8m.json).
