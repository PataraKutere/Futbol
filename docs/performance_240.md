# EDO 2.4: exact CPU and conservatively invisible GPU-work reductions

## CPU (normal match and accelerated bench)

Pressure-support runner selection evaluates two separate candidate zones.
For each candidate, the original hot loop recomputed the same opponent
forecast (and almost all teammate spacing) for every eligible runner.
The new implementation evaluates candidate geometry once, lazily when a
runner qualifies. The two smallest teammate distances preserve the exact
receiver-exclusion rule, including equal gaps. All original scores,
ordering, weights, travel filters, eligibility, prior-route continuity,
and current live roster values are unchanged. No across-tick position
cache, altered tactical cadence, new RNG, or simulated-time skip.

In the final shared-host paired benchmark, 5 alternating rounds of 200
plans gave median **279.489 → 86.863 ms** (68.9% lower for this measured
operation, not whole-game speed). All 1,400 actual per-receiver scores
and 140 previous/no-previous-plan geometry fixtures matched exactly.
An earlier paired round gave median 587.641 → 185.462 ms.

A separate actual career spectator match advanced exactly 1,800 fixed
physics ticks at requested 4×. Baseline and candidate had identical
hashes at all 30 checkpoints for all 22 physical positions/velocities,
stamina, ball and ownership, facing, animation action/phase, RNG, score,
pass and shot data. Both advanced 30 active simulation seconds with
score 0–0, 3–5 finished passes, 1–2 shots. Existing bench governor,
fixed 60-Hz simulation step, save schema and controls remain intact.

The five-second wall tests were severely shared-host CPU constrained by
other concurrent tasks (normal headless frame rate around 7 FPS). They
are recorded only as illustrative real-clock evidence, not a device or
controlled benchmark: old requested 4× yielded 3.72 sim s / 5.11 wall s,
candidate 5.32 sim s / 5.01 wall s. The deterministic exact results and
paired hot-loop measurement are stronger evidence.

## GPU / renderer work

Stadium instance batches use one exact native 3D float buffer submission
instead of separate transform and color calls per instance. Camera-facing
roof panels retain the same categories, exact source transforms/colors,
visible prefix and count; at most eight recently used packed variants per
batch avoid repeated native setters when turning the camera back. The
actual GL/Vulkan instance data are unchanged: native per-instance setters
and packed buffer were verified equal on the Mobile Vulkan renderer.

Each original spectator MultiMesh still contains both complete stands,
without any new draw batch, shader, material, mesh, animation or LOD.
Using actual full-mesh AABBs, a complete stand is excluded only if one
actual camera-frustum plane places its entire transformed geometry
outside the viewport conservatively by a 0.5–1m margin. Both groups are
restored the moment their conservative bounds may be visible; no viewer
position, crowd model or visible density is changed. The original three
shared batches and full installed 30,948-triangle neutral stadium
geometry count remain unchanged. No new render passes. Immutable source
prefix buffers are shared where ordering already agrees.

At 16 actual camera orientations the headless geometry test verified
only entirely outside-frustum stands were omitted; maximum 908/1,370
spectators (16,344 person triangles) are conservatively outside a view.
Unchanged masks do not resubmit a GPU buffer. Actual **Mobile Vulkan
llvmpipe** static broadcast, identical camera and scene:

- 462 fully invisible spectator instances removed from submission.
- Render primitives **332,602 → 324,286** (8,316 fewer).
- Draw calls **80 → 80**.
- The full scene's sampled player-edge pixels varied in 2–7 of 46,080
  samples across both repeats (reported, not hidden). Isolating the same fixed stadium scene,
  hiding gameplay actors identically in both captures, produced an
  **exact match of every framebuffer byte** before/after culling.

The actual new performance suite passed 7/7 headless and 9/9 software
Mobile Vulkan; old focused suites retained all previous thresholds.
This does not establish FPS, thermal performance or timing on a physical
POCO X6 Pro. Those require the user's own device and rate-specific probe.
