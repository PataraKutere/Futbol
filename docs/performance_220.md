# EDO 2.2.0: measured fixed-step workload and bench pacing

**Device feedback before the package (user's real POCO X6 Pro):** 120 target,
43.4 average FPS, p95 65.5 ms / p99 74 ms, 99.3% late frames, adaptive
resolution already 72%, 157/181 average/max draws. Bench at requested 4×
14–16 FPS. No post-change physical-device measurement has been made here.

## Real work removed, not an event/animation/physics rate reduction

- The seven candidate dribble directions formerly walked the same live
  roster seven times and fetched endpoint clearance through seven more
  native roster scans. Within this pure calculation no body can move.
  The new candidate loop uses the original ordered relative positions/
  rival flags and exact opponent endpoint distances. Immediate live
  position values, strict tie comparison, angle scoring, and all
  existing thresholds are unchanged.
- The offside line uses a linear two-largest selection (equal defenders
  count separately), replacing the temporary sorted array; passing risk
  reuses a defender's position/velocity/ratings over its three samples.
  All pass/rule inputs remain live and data are not reused across drives.
- In accelerated spectating and persistent real rendering below 50 FPS,
  coalesce only ordinary pose uploads to native Skeleton3D: every
  physical tick still calculates actual pose, animation/phase timers,
  IK and contact math. The exact latest pose is uploaded before render,
  explicit contact or replay capture; higher sustained frame cadence
  restores the original immediate mode. No interpolation, time skip,
  LOD of physics/AI decisions, or reduced collision authority. In the
  repeatable low-render test, 180 ticks each gave 181 vs 46 uploads
  (135 redundant submissions removed) and exact submitted rotations.
- The user may request 1×, 2× or 4× as before. A 4× request uses a
  240 Hz wall schedule at unchanged 1/60 simulated second per tick. At
  15 FPS and Godot's 8 maximum physics steps per render frame this is
  only about 120 ticks/s (~2×), not 4×. The bench governor measures real
  wall/physics throughput and only falls back under sustained missed
  throughput or extremely slow rendering. It preserves the requested
  number, displays the lower effective scheduling rate, and slowly
  restores speed only on sustained measurable headroom. Normal gameplay
  and substitution, completion or exit restore the original clock;
  no career or rules clock values are fabricated.

## Reproducible verification

The new tests/performance_220.gd suite passed **25/25**, including 160
changed physical athlete geometries, exact reference comparisons for
offside/dribbling/pass risk, 5 paired 1400-query workloads (last shared-host
median 159.07 → 45.33 ms; an earlier paired round 119.33 → 47.70 ms), exact
submitted weighted pose at real presentation/replay/contact boundaries,
low-render hysteresis, and real career bench button, substitution, fixed
dt and telemetry.

A separate 1800-tick career bench comparison of source baseline and
candidate (seed 69511) generated identical hashes at **30/30** checkpoints:
22 positions, velocities, stamina, physical phase, facing, animation
actions/contacts, real ball, possession, RNG, pass/shot/keeper counts and
score. Both advanced exactly 30 active simulation seconds, passes 3–5,
shots 1–2, score 0–0. See evidence JSON.

A short real-wall Godot headless CPU benchmark (not a device benchmark),
five seconds/case, gave the following illustrative samples. These are
shared-host wall runs, not a controlled POCO speed claim:

| Rate | Original FPS | Candidate FPS | Original sim s / wall s | Candidate sim s / wall s |
|---|---:|---:|---:|---:|
| On-field 1× | 109.4 | 116.7 | ~1.00 | ~1.00 |
| Bench 1× | 119.0 | 119.5 | ~1.00 | ~1.00 |
| Bench 2× | 75.8 | 111.0 | ~1.99 | ~2.03 |
| Bench 4× request | 20.1 | 28.1 | ~2.66 | ~3.33 |

The 4× candidate remained request 4×, governor settled on effective
schedule 3× after observing overload; it advanced 16.7 actual simulation
seconds in 5.016 wall seconds (against original 13.5 in 5.076). Script
callback mean 5.343 → 4.364 ms, a noisy wall observation only; the paired
pure-query and submitted-pose tests are stronger causal evidence. No
fixed-step gameplay, tuning, or test thresholds were weakened.

The opt-in device probe retains previous frame/late/touch/draw readings,
plus actual script callback timing and nested team/animation timings,
engine-wide process/physics monitors as distinct values, and requested /
effective-rate wall frames and observed simulation seconds. Displayed
rate-specific FPS / approximate real × values use actual elapsed time.
Engine-wide monitors are not GPU timestamps or temperature.
For meaningful next physical test use the same career fixture and 120
target, MSAA off, adaptive quality same; compare rate buckets (1×, 2×,
4× requested) rather than only combined average.
