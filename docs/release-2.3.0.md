# EDO 2.3.0 — controlled match exit, football training and camera visibility

Base exact EDO 2.2.0 remote b8b76df0636530121f00c7656ecb742e16704652
tree e148f05732a9e680d59d15f9aba094ada67c6903; package com.patarakutere.futbol
and original Android signer and records unchanged, versionCode85.

## Pause and explicit exit

The on-match HUD action opens a native pause card instead of routing to the
career hub. Local matches freeze wall-clock-independent match time, ball,
players, animation, audio and all action inputs. Bench 1/2/4× scheduling
is restored on continuation; Android back opens the same menu. The explicit
exit requires confirmation and discloses the outcome: a competitive
abandonment records administrative 0–3, consumes the fixture and awards
no personal grade/XP/bonus/cap, no retry exploit; academy tryout consumes
its real attempt, test match has no career effect. Existing system
background/closure checkpoints remain restorable but the career mutation
lock covers actual sidecar-resume state, stat allocation, profile editing
and weekly/management routes (including direct core calls). LAN does not
unilaterally pause the remote match; local inputs are neutral while the
menu is open and disconnect requires confirmation. No save-schema break.
New actual touch/click/wall-clock, physical transforms, audio-bus guard,
actual 4× restoration, forfeit/cup/academy, save-resume and local TCP
peers tests 41/41. Existing smoke, dashboard, career management, creator,
duration and LAN suites green. Dummy audio verifies pause/mute state,
not audible real-device performance.

## Weekly football training rebuilt (not creation tests)

All four training modes have new physical drills and different field
setups: moving teammate lead pass with tap/hold/release delivery, a moving
goalkeeper with field aim/charged shot and real save/deflection, sprint
through a timed entry gate then controlled direction cut into exit gate,
two-gate continuous ball/analog cone slalom with real skill contact. The
old static sliders, stationary balance rings, button grid and single-cone
stations are removed in actual weekly gameplay. Same six attempts,
60-second cap, 9-second movement legs, actual success +5 XP max30/week,
practice/no double-reward/save schema remain. 164/164 real touch+field
tests, 20/24 true hits over four weeks, exactly100 XP including level-up
remainder. Actual sprint entry 7.666m/s, cut min 5.177m/s, dribble
travel ~7m, real goalkeeper intercept and rebound. Old input-specific
fixtures were adapted only where user requested obsolete mechanics
removed, and expanded stronger physical assertions, not weakened XP,
save, timeout, or contact. See docs/WEEKLY_TRAINING_230.md.

## Camera visibility and five-point star

Prior roof avoidance clamped the camera side position independently of
the target, making the view steep; restart routine lifted the camera.
Now the original selected mode's intended forward basis, pitch/FOV and
view depth are preserved. Camera and aim translate together for actual
HUD-safe visible athlete/ball composition; near-camera stand roof/fascia
instances alone hide on that side, far venue and physical colliders
remain. No extra roof draw batches; invisible-instance prefix changes
only on camera-facing side transition. The triangle texture is replaced
by actual outlined five-point golden star at original proportional
size. 296/296 real headless fixtures cover four modes, six extreme
locations, both orientations, simulated cutout, moving camera angle
preservation, safe-area and genuine source occluder rays (17→0 near
broadcast side). Existing camera, athlete, controls, stadium, LAN and
graphics tests preserved. Physical POCO verification still pending.

Actual 1280×576 software Mobile Vulkan training capture verified 8/8
ready/active views of all four redesigned drills (pass62/63,
shot76/77, sprint85/85, dribble90/90 draw calls). Old facility gate
now 89/89 headless and expected 103/103 render checks with the same
14 screenshots, reflecting additional real actor/geometry checks.
Final camera fixture includes distant-ball user visibility (300/300).
Three actual Mobile Vulkan screenshots 1280×576 for east day,
west sunset restart, and night corner were visually inspected: near
roof gone, far architecture retained, five-point marker stays visible.
