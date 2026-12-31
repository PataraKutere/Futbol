# 0.20 event frequency: byline opportunity

This is a narrow AI behavior experiment, not a quota or a referee counter change. Existing event thresholds remain unchanged; the normal whole-ball line-crossing and release-time offside paths still own every restart.

## Diagnosed limitation

The original wide dribble path stops actively seeking an outside corridor at attack depth 38 m and the cross selector may release immediately when the winger reaches |X| 28 m, even with an unpressured route and a teammate whose depth is well short of the goal area. That can avoid a legitimate byline attack entirely. The revised decision maintains the same bounded 4.4 m physical dribble target search, but considers the outside path through depth 46 m. A short cross deferral is permitted only from depths 34–44 m, for a genuine forward-facing winger with stamina, clearance of at least 3.4 m, a clear path and projected travel that beats all relevant nearby defenders. If the receiver is already advanced, or if pressure blocks that route, the original cross remains. No direction is forced across a boundary; no ball teleport, contact radius, speed, offside tolerance, thresholds, save, RNG routine or law changed.

## Focused evidence

The two mirrored tests/byline_carry_020.gd fixtures passed 18/18. Tests verify the clear lane and outward advancing target, no immediate cross into unadvanced support, preservation of cross when closed/advanced, and the byline cutoff. In actual 35-tick movement/contact simulation wings start at x ±29.5, z ±38 and finish at x ±30.6634, z ±41.7937; balls remain live inside pitch, at approximately x ±30.9, z ±42.38. These are actual character and rigid-body positions. Older focused checks (5 AI progression, 14 boundary balance, 28 boundary priority, 30 corner adaptive, 16 corner direct, 20 event opportunities, 52 rule realism, 13 width balance) passed 178/178 without weakening.

## Actual five-pair matches

Exact base 7daf8af; same five deterministic six-minute fixtures (the scripted user-side direction test, not human Android gameplay). All ten reached match finish; all candidate games passed direction policy with zero invalid manual passes, and all nine historical MATCH_FLOW seeds passed the unchanged gate.

| Seed | Shots B→C | Goals B→C | Completed/attempted passes B→C | Throw B→C | Corner B→C | Goal kick B→C | Offside B→C | Foul B→C | Yellow B→C |
|---|---:|---:|---|---:|---:|---:|---:|---:|---:|
|1415|18→16|3→2|78/98→70/94|4→4|0→0|0→0|0→1|3→3|1→1|
|1425|18→22|1→7|76/101→72/98|7→3|0→2|1→2|0→0|0→2|0→1|
|1435|24→18|5→3|73/88→74/92|3→1|1→2|1→0|0→0|2→4|1→2|
|1445|20→21|0→2|71/87→72/89|2→2|0→1|1→1|0→0|2→4|0→2|
|1455|21→20|2→2|77/92→73/91|2→5|1→2|0→4|0→0|2→2|1→1|
|Total|101→97|11→16|375/466→361/464|18→15|2→7|3→7|0→1|9→15|3→7|

Red cards 0→0; possession-free time 33.81%→33.29%; pass completion 80.47%→77.80%. Natural corners, offside and fouls improved, but throws and pass completion declined. Byline gain is a measured trade-off rather than a blanket balance improvement. The candidate mean per 90-equivalent game is **shots 19.4, throw-ins 3.0, corners 1.4, offside 0.2 and fouls 3.0**; desired approximate targets 20/20/8/2–3/14 respectively are not reached (only shots close).

The real rules are intact: seed1415 registered one intended recipient flagged at kick who subsequently actually met the ball, whistled by the existing foot_receive path at 169.9833 simulation seconds at [19.8,0,-40.13], blue #7. Four other flags across the five candidate matches were not fabricated (4 flagged releases total, one intended pass and three shot flags). The hard 5955357395767669803 90-second flow seed also produced one real offside. No player position alone generated a call.

## Diagnosis from actual event traces

- Last four metres before touchline: 10692/108260=9.88% of active steps baseline, 13386/108028=12.39% candidate. Near-goal-line dwell 5.39%→5.71%. Wide outlets 68→80, crosses 34→37, defensive blocks 11→15, clearances 19→14.
- Wide opportunity episode closure: controlled before reaching wide zone 137→115, controlled back inside 107→89, intercepted 42→48, shot 20→25, actual crossing 21→22, goal 1→1, unresolved 17→33, stopped 0→0. Most ball episodes are legitimately recovered or circulated inward, not lost beyond a line. Do not turn controlled recoveries into fake restarts.
- AI standing/slide launches 43+6→36+4, completed clean challenges 38→35, actual AI challenge fouls 0→1, geometry-screened unsafe launch rejects 718→660. Tackle and keeper contact geometry are explicitly outside this isolated change; further contact work should be grounded in real approach/boot/body timing, not forcing illegal challenges.
- Offside snapshots 4→4; baseline all four shot-related, candidate one intended pass flagged and three shot flags. Timed depth-run near-line frames 9→15, real beyond-line steps 0→0. Existing committed runner still seldom reaches the line, so this remains a clear next diagnostic area. No stricter offside tolerance or compulsory illegal passing was introduced.

This is the isolated event workstream. Combined 0.20 integrations need their own exact regression and full-match measurement; do not present isolated figures as combined or as physical POCO X6 Pro results.

### Rejected extra clearance experiment (no improvement)

A second isolated experiment, based on the accepted byline commit f11c93d, expanded emergency clearance opportunity only to genuine defensive-third pressure: defender |x| 16.5–22.5 m, own depth at least 20 m, nearby pressure within 2.1 m, forward path blocked, no attainable safe teammate including keeper, and a predicted safe outward-forward lane. It never specified a line-crossing result. The 14/14 bilateral physical fixture passed (pressure, safe teammate, missing pressure, blocked route, actual initiated release and actual touchline crossing), and the first two historical hardest MATCH_FLOW seeds were exactly unchanged.

However, all five complete paired six-minute matches reproduced **every pass observation, pass intent, direction gate and full REPORT record byte-for-byte** (seed record counts 190, 198, 186, 178, 184). The guarded opportunity never changed a real match. No gain in throw-ins, pass completion or any other measured event. The behavior and its isolated fixture were therefore **removed/rejected**, rather than shipping additional ineffective complexity. Further relaxations without a measured football reason were not attempted.

Separate investigation detail: the existing kick pipeline treats a null AI clearance receiver as permission to choose the nearest teammate, even if the teammate is far from the actual clearance target. A focused artificial arrangement exposed chosen receivers some 54–60 m from the ball; this is legacy behavior, not a newly introduced defect. A future dedicated clearance mode should explicitly suppress intended-receiver fallback and validate equal physical clearance, correct statistics and receiving behavior. This was not altered in the current workstream; it overlaps the shared pass pipeline and requires its own regression evidence.
