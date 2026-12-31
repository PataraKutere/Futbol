# Unified gameplay and career update (code/test package; APK export paused)

The user requested one development package, not multiple release APKs. The package retains installed release metadata and Android package/signing configuration; ordinary `push` runs tests/renderer validation only. Explicit `workflow_dispatch` with `build_apk=true` is required for an authorized export. No APK has been generated for this package.

## Integrated work and verification

| Item | Actual implementation | Integrated focused gate |
|---|---|---|
| Pass/through assist | Independent optional setting, bounded camera-plane and actual receiver lead, manual strong intent/power unchanged, real interceptions | 129/129 |
| Cross assist | Bounded 4°/8° correction on eligible moving target, actual physical same-strength flight | 61/61 |
| Shot assist | Bounded optional correction preserving shot power/style, input snapshot and real defender/keeper outcome | 61/61 |
| Career selection | Dedicated settings modal, 3 assist selectors, safe reset with explicit confirmation, focus on save slots | 38/38 + 48/48 |
| Career dashboard | Real actionable tap-area navigation, legible rating/GEN, no fake 0/0 when no data | 36/36 |
| Movement | Actual high-speed brake/plant/depart, measured facing/velocity alignment and no 180° response regression | 83/83 |
| First touch | Aerial cushion/redirect/open touch based on actual momentum, 2nd real boot contact required, no hidden impulse during locked pose | 93/93 |
| Defense/keeper | Curved pressure cover, fair actual contact, 1v1 keeper approach and damped directional parry | 39/39 |
| Turf/audio/camera | Measured gait-locked steps, bounded 4 footprint batch, real impact sound and damped camera | 23/23 |
| Natural events & performance | Genuine reachable byline carries, 2 rejected non-beneficial experiments retained only as evidence; no quotas, bounded sound selector allocation, 60/120 fixed physics fidelity | 18/18 + 19/19 at each cadence |

Existing audio priority 30/30, footstep audio 34/34, stadium atmosphere 55/55, old backup 14/14, all nine unchanged historical MATCH_FLOW gates and all five full six-minute match reports passed. All manual direction gates invalid=0. The 60/120 actual headless engine run used identical 480-tick gameplay signature `a607f62d3986fa7523515d903de43248a2bfeb2de42c687dac8ca907d8652e18`. This is **not** a measured POCO X6 Pro FPS or thermal result. Actual renderer gate is part of test-only CI.

## Paired 6-minute scripted user + AI match results, final integrated tree

Identical five seeds and policy to previous verified 0.19.0 (scripted human-side direction inputs, not a physical phone player). Each match completed with no invalid direction results.

| Seed | Goals | Shots | Completed/attempted passes | Throws | Corners | Goal kicks | Offside | Fouls | Yellow | Red |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1415 | 2 | 19 | 76/90 | 0 | 0 | 0 | 0 | 2 | 0 | 0 |
| 1425 | 3 | 19 | 72/91 | 4 | 1 | 2 | 0 | 0 | 0 | 0 |
| 1435 | 5 | 19 | 70/89 | 1 | 3 | 1 | 0 | 4 | 1 | 0 |
| 1445 | 2 | 20 | 73/86 | 1 | 1 | 0 | 0 | 5 | 2 | 0 |
| 1455 | 2 | 18 | 66/87 | 4 | 0 | 0 | 0 | 1 | 0 | 0 |
| **Total** | **14** | **95** | **357/443** | **10** | **5** | **3** | **0** | **12** | **3** | **0** |

Previous 0.19.0 integrated → this candidate: shots 101→95 (20.2→19.0), goals11→14 (2.2→2.8), pass375/466 (80.47%)→357/443 (80.59%), throws18→10 (3.6→2.0), corners2→5 (0.4→1.0), goal kicks3→3, offsides0→0, fouls9→12 (1.8→2.4), yellow3→3, red0→0, loose33.81%→32.82%. **Natural match event targets remain unmet; shot frequency is close and corners/fouls improved, but throws regressed and offside remains absent in combined samples.** Never treat the isolated byline experiment's statistics as the final product's result or manipulate event counters. The proposed additional guarded clearance produced no real match change and was rejected. No artificial possession or event counters were introduced.
