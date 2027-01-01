# EDO 2.2.0 — performance, live UI and field presentation

Starting point: EDO 2.1.0 tree 1939df0156d4e9553a7a0c1d7ba158c2656effbe.
The independent 2.1.0 final build's Vulkan radar shutdown correction is included;
no game behavior or scoring assertions were bypassed. VersionCode 84, package
com.patarakutere.futbol, original Android signer and save format retained.

## 1–2. Actual work reduction and accelerated viewing

The POCO X6 Pro owner measured 43.4 average FPS in a 120-target career
match (MSAA off, adaptive render scale reached 72%, p95 65.5 ms, p99 74.0
ms), with 14–16 FPS at requested 4×. A 40 FPS fixed game cap does not exist.
The 4× scheduler had to run 240 ticks/s while keeping the 60 Hz simulated
physics step; a slow 15fps frame stream can only support ~120 physics
ticks/s with the default eight maximum steps/frame. Real throughput is
not the displayed request.

Performance improvement uses exact offside two-maximum, ordered local
dribble and passing risk geometry, and defers redundant weighted skin
submissions only during accelerated spectating or a persistently slow
frame stream. All pose calculations/contact events still run; the latest
exact pose flushes before drawing, contact or replay. Bench load governor
retains requested speed and transparently adjusts the effective schedule
when sustained overload makes real progress worse. Normal control/tuning
and save records are unchanged. Added real per-rate frame and simulation
throughput/physics/AI/animation metrics. The combined 25/25 suite passed,
with 1400 dribble lookups taking 157.907→51.614 ms in a paired host
benchmark (not phone), 181→46 skin uploads across 180 ticks, each exact
submitted pose. Prior paired 1800-tick bench recorded 30/30 identical
roster/ball/score/stamina/RNG checkpoints. Real-wall headless host measured
4× request 20.1→28.1 FPS and actual 2.66×→3.33× progress; candidate
settled at 3× under overload. These are host observations, NOT POCO
FPS, GPU timings, thermals or end-to-end touch latency. See
docs/performance_220.md and evidence JSON.

## 4. Athlete receiving, dribbling, gait

Predictive receiving pose with foot preference hysteresis, actual support
anchor held during moving anticipation, released smoothly; stride response
and direct dribble torso load adapt to ball direction without physical
velocity change. 40/40 at both 60/120 gates. Physical teammate pass travelled
to a real receiving player after 3.295 m run, 14 prep frames and six weighted
anchor samples with maximal 0.00000382 m drift. Preview from 2.6 m ahead
reaches the 0.541 m pocket without issuing physical contact. Existing
contact, timing, dribble and movement tests preserved.

## 5–9. The five user-approved visual references, implemented in the real game

20:9 and 16:9 responsive, slate/emerald, shared native style and no screen
blur. Real slot cards and selected career shortcut, weekly training,
journal, Wi-Fi lobby, test match, controls guide and settings routes, six
original SVG icons. Match HUD has existing real context actions, pressure,
radar, target/charge and explicit cancellation. Native 28/28 headless and
33/33 actual software Vulkan (seven captures; home 80 draw calls at both
tested aspects). HUD actual software capture 162/154 draw calls vs
178/170 while charging; not phone benchmark. Touch and control assertions
remain unchanged.

Career/transfer dashboard includes real player progress, actual offer
terms and scouting, chart from measured match form and read-only review;
weekly selector has four real modes and true XP/attempt budget, physical
training shows active/ready state and numbered results. Creator displays
all five test outcomes and computes seven actual ratings from the same
production formulas, then allows explicit save. No new career schema.
81/81 headless and 86/86 actual integrated Mobile Vulkan, four screenshots
covering transfer, selector, training and creator. Both screen ratios and
1024×576 narrow layout tested. All 2.1.0 facility work preserved.

## 10. Ground/stadium/materials

Natural pitch wear/light and cloth/athlete material revisions, true existing
geometry and artist textures; no expensive blur/new stadium batches.
57/57 new and 559/559 eight existing material/scene/camera suites.
At identical real software Vulkan viewpoints, draw calls and triangles
match 2.1.0: face53/231338, grass59/328234, broadcast79/271264.
Night80/280810 captured successfully. No physical GPU/phone FPS gain
claimed from these screenshots.

## 3. Natural rule balance

Separate five paired 6-min real scripted controller games on the same
seeds (see matched evidence). Preserve true geometry, boundaries, fouls and
offside eligibility; no inflated events, arbitrary flags or weakened
gates. Final variant and measured statistics recorded with release evidence.

## Integrated release gate

Before independent rule variant integration, all 199/199 current local
workflow suites passed. Final exact integrated run, five direction-match
gates, original signer/ARM64/version/hash, real UI/render captures and
GitHub build are required before final APK delivery.

After the first integrated pass, the bench speed control was anchored below
the live career status card rather than overlaying it. 12/12 actual click
and safe-area assertions passed at 1280×576, 1024×576 and 960×540; actual
Vulkan 960×432 capture confirmed no overlap and zero pending weighted pose
uploads at draw. The 2.2.0 integrated old radar Vulkan gate also passed
16/16 and exited normally after explicit cleanup (loaded software host
needed the 180 s bound, no assertion bypass).

## Additional requested 45/90-minute match-flow correction

The real kick event may be committed one tick before the physics server
publishes the new instantaneous ball velocity. The previous deadline code
could use stale stationary velocity and end the match during that genuine
shot/cross. The same-frame authoritative release vector now informs the
period decision and future ticks use actual physical velocity. Progressive
dangerous attack, crossed/shot ball flight and credible rebound complete
before the whistle; backward/retreating possession, clear gain by opposition
or resolved danger ends promptly. Original ordinary cap remains 6/9/12 real
seconds scaled with 4/6/8-minute matches. An earned penalty is allowed one
bounded genuine kick, advantage remains real; no fake event. Extra-time
state accompanies LAN host snapshot and optional resume fields, no career
schema migration. New 41/41 (includes real on-disk penalty waiting and
post-release resume), old 37/37, LAN21/21, boundary16/16 and rules52/52.

## Additional weekly physical drill repair

Four real training modes now have mode-specific field framing, full
target-plane aim line (rather than 4 m arrow for 14 m target), projected
shot landing/height guide, clear active target feedback, fixed always
visible footer and distinct left movement/right action touch ownership.
One real input cannot register twice. Real screen-coordinate click/touch
drives each of four drills: 5 hits and 1 miss each, total 20/24, exact 100
XP gained over four weeks including level-up remainder. No duplicate
reward, wallet/profile intact and 60 s idle expiry. Successful measured
shot guide crossing error 0.00084–0.00547 m. New 155/155; existing
facility87/87, pass34/34, shot/sprint41/41, dribble66/66 remained intact.
All four repaired weekly modes also produced actual 1280×576 Mobile Vulkan
captures: pass74, shot88, sprint77, dribble83 draw calls. Source UI was
checked on the actual rendering backend; no physical phone claim.

### Natural-event final decision
20 real complete six-minute scripted-controller games: five exact common
baseline seeds and five per candidate. The combined shoulder + receiving
candidate regressed natural throws12→7 and corners7→2, shot72→63; the
shoulder-only candidate preserved pass/shot, but throws12→8, corners7→3,
cards increased. The structural early onside approach candidate added
11 starts/561 real run frames vs old4/147 and 10 near-line frames vs0,
with shots72→74 and pass completion87.68→88.40%, but throws12→8, corners
7→0 and actual crossings16→9, fouls16→12. One real pass-time flag correctly
did not lead to an offside whistle because the player wasn't involved.
All candidates passed fixed gates; nevertheless they are not shipped
because they degrade actual boundary opportunity. Production keeps the
2.1.0 natural-event balance. Target frequencies remain unresolved, not
manufactured. Full comparisons and source-level cause audit are in
docs/balance_220_validation.json. The separate last-attack whistle fix is
a genuine rule correction, not a change intended to inflate counters.
