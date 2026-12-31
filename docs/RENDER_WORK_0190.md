# EDO 0.19.0 – exact render/animation workload reduction

No game mechanics, physics ticks, player attributes, presets, save schema or
60/90/120 FPS preference behavior changed. The previous visual quality and
single-surface atlas remain.

* CMU source-frame cache: immutable recorded quaternions lazily normalized once
  per clip/segment, then the same slerp/normalization and sagittal reflection.
  Exactly 22,110 samples across all 15 segments, 11 joints, both mirrors and
  clamped endpoints equal the old output. All source clips together hold at most
  3696 quaternions (59,136 raw float payload bytes; host debug engine static
  allocation delta while filling the cache and checking was 99,784 bytes).
  This is a modest bounded memory-for-CPU tradeoff, **not** an APK RSS claim.
* Player skin sync: same 14 weighted skeleton rotations and setter order, direct
  writes avoid 2 temporary arrays per athlete update. Exact pose equality
  against the old setter path checked on all 22 athletes across eight poses.
  At 60 physics ticks/s, 44 temporary arrays per 22-athlete tick are removed
  (2640/s if all athletes update; no new render-rate animation ticks).
* Radar: same one indexed mesh, 100 positions/UVs and 150 indices in normal 11v11.
  The old path rebuilt a complete surface on every redraw. After the initial
  surface, only the actual 800-byte 2D position buffer is updated if people or
  ball move; unchanged frames upload nothing. UV/index topology rebuilds once
  when active roster/star changes. Actual surface format is verified for the
  position-only upload; incompatible layouts automatically fall back to a
  complete rebuild. Dynamic bounds are kept current. Geometry exact against
  prior producer across 40 animated inputs; red-card and bench updates tested.
* Full Vulkan CI checks a live blue minimap player marking pixel after moving
  an actual athlete, then verifies dismissal removes the color. No screenshots
  created for distribution. Same atlas and same one surface remain.

Five alternating before/after helper rounds on the **host CPU** (not physical
POCO FPS; concurrent workload causes variance):
| Workload in each round | Old median | New median | Reduction |
| --- | ---: | ---: | ---: |
| 70,400 mocap samples | 513,469 µs | 361,865 µs | 29.5% |
| 1,500 full moving minimap frames | 249,755 µs | 127,298 µs | 49.0% |
| 4,840 actual athlete skin updates | 86,121 µs | 34,575 µs | 59.9% |

Headless gate `render_work_0190.gd` 12/12. Existing HUD_BATCHING 23/23,
HUD_PERF 6/6, CMU_MOTION_0143 16/16, CMU_MOTION_0149 26/26,
MOTION_POLISH_0180 29/29, CONTACT_ANIMATION 9/9,
RECEIVE_VARIATION_0150 63/63, MOBILE_READINESS 11/11 and
RENDER_FPS_PREF 21/21 passed unchanged.

CI actual renderer gate:
`godot --rendering-method mobile --rendering-driver vulkan --resolution 1280x720 --script res://tests/render_work_0190.gd -- --render-proof`
requires 14/14, including actual framebuffer blue marker arrival/disappearance.
No local Vulkan ICD available; physical phone FPS/thermal behavior unmeasured.
