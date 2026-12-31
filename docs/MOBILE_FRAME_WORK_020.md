# 0.20 – active-match frame workload and mobile verification

No world/AI simulation, gameplay coefficients, frame cap choices, physics tick
rate, animation, rendering quality or career save schema were changed.

## Live audio allocation removal

The live match already chooses the two closest eligible non-user athletes at
every active physics step for distance-attenuated grass sounds. The previous
implementation allocated a candidate Dictionary for every athlete in range,
built a sorted list of two, repeatedly fetched the listener's global transform
and re-stopped empty voices. The new implementation scans the same roster
once, with two fixed candidate references/distances and exactly the original
planar length, strict comparisons and tie order. Existing slots, physical
foot-contact validation, actual audio pitch/variation RNG sequence, distance
gain, stoppage and voice limit remain unchanged. Already-empty idle voices
no longer receive redundant stop commands or new empty dictionaries.

Verified 160 real-roster position/order variations, equal-distance tie,
invalid/controlled athlete and exact 12 m boundary. A 145-tick actual
CharacterBody3D grounded movement and nearest swap compared both implementations
exactly, including slots, stream, phase, pitch, gain, RNG and event counts.
Audio driver was Dummy, so this is behavioral/mixer state verification rather
than physical speaker acoustics.

Five alternating 3200-selection paired rounds with 21 candidates per frame:
- Fixed simulated cadence 60: host median 71,986 → 24,805 µs (65.5% less).
- Fixed simulated cadence 120: host median 43,006 → 16,925 µs (60.6% less).
- 67,200 candidate Dictionaries per old workload versus zero in the new
  selector. Two existing remote voices are unchanged. These are local host
  helper timings and deterministic allocation-count savings, not phone FPS
  or measured Android RSS savings.

## Actual live-match audit

Four real 22-player match runs: configured rendering preference 60 and 120
in each fixed simulated process cadence (60 and 120). All run 480 physics
ticks with 60 Hz physics and unchanged Engine.time_scale. Real kickoff and
normal match AI/ball advance, without synthetic score or clock. At fixed
cadence 60 there are 480 process frames, at cadence 120 there are 959–960;
every run reaches 7.98333333333331 active simulated seconds with identical
full gameplay signature (22 players' positions, velocities, stamina, roster,
ball position/velocity, score, possession/phase, RNG, shots/passes):
`924edb512866c8871f9bf0e32750fffde329d41b33579126967115304f1a3f13`.
Replay remains bounded, diagnostics remain opt-in, and all runs have 560
engine nodes both after warmup and at completion (transient setup objects
are collected).

Measured **host headless wall physics-callback intervals**, no vsync or GPU:
| Fixed process cadence / configured cap | p50 | p95 |
| --- | ---: | ---: |
| 60 / 60 | 5.035 ms | 7.590 ms |
| 60 / 120 | 5.407 ms | 7.187 ms |
| 120 / 60 | 6.367 ms | 8.158 ms |
| 120 / 120 | 6.721 ms | 8.947 ms |

Host Godot debug static allocation samples ~86.16–87.44 MB over the four
runs; these include loaded resources and the bounded replay history, and are
not Android RSS/process memory. Engine timing monitor values are additionally
logged as sampled/cached diagnostics, not assumed to equal exact individual
CPU work per physics frame. Headless elapsed timing varies with host load;
no absolute timing/FPS threshold was invented.

## Regression / device limit

- `mobile_frame_work_020.gd`: 19/19 at fixed simulation cadence 60 and
  19/19 at 120. The CI gate compares the exact full-state signature for both
  runs, not their timing.
- AUDIO_PRIORITY 30/30, FOOTSTEP_AUDIO 34/34, CONTACT_FEEDBACK 23/23,
  DEVICE_MATCH_PROBE 26/26, MOBILE_READINESS 11/11, RENDER_FPS_PREF 21/21.
- The future workflow keeps existing real Vulkan screenshot/render gates.
  This local host has no Vulkan ICD, Android phone connection or temperature
  sensor access. Actual POCO X6 Pro FPS, GPU rendering rate, power/thermal
  throttling and physical audio remain **unverified**, not passed. The
  existing opt-in PERFORMANS HUD can provide application-side frame/latency,
  draw-call and two-match histories on the real device once a package is
  authorized, but it cannot measure chip temperature. No APK or release
  produced by this work.
