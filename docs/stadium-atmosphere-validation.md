# Stadium day / sunset / night validation

The visual preference is shared across career slots in `user://control_preferences.cfg`:
`[presentation] stadium_atmosphere = "day" | "sunset" | "night"`. Missing and
invalid legacy values fall back to the former daylight look. No career/profile
schema changed. The actual title and career menus expose the same Turkish
choices; the match reads it at startup.

- **Day:** natural directional sunlight, moderate ambient light, subtle horizon haze, lamps off.
- **Sunset:** warm gold horizon, low-angle directional light and softened ordinary shadow filtering; lamps warm from partial to stronger emission in at most 51 small updates across the match.
- **Night:** cool navy sky, visible lamp panel emission and cool directional key/fill. Existing shared bowl materials are darkened separately from the pitch/kits/ball. No false visible sun.
- All use a real ProceduralSkyMaterial with 32-pixel radiance, no volumetric fog/glow, no additional shadowed light, and original Mobile renderer/FPS/FXAA settings. The original two turf batches, pitch dimensions, goal colliders, ad assets and football physics are retained.
- Low-poly end stands reuse the existing shared colors and seat batches. 640 additional distant one-box seats are at most 7680 extra geometry primitives (estimate, not measured draw-call count); actual CI capture must establish visible workload.

Local Godot 4.8 headless results: stadium_atmosphere 55/55, render_quality 19/19,
visual_quality and hud_profiles zero failures, mobile_readiness 11/11,
match_presentation 22/22, smoke 280 PASS / 0 failures. Actual entry/career UI
selection, old preference migration, three live lighting states, dusk progression,
legacy save integrity, 11v11/collision invariants are covered. Threaded career
scene shutdown logs 18 RefCounted warnings also reproduced on untouched 0.12.26;
the new test therefore reports the warning rather than concealing it.

Real Vulkan capture command (CI has Xvfb/Mesa):
```
xvfb-run -a -s "-screen 0 1920x1080x24" godot --rendering-method mobile --rendering-driver vulkan --resolution 1920x1080 --script res://tests/visual_capture_atmospheres.gd
```
The script freezes the same 01_hud fixture/camera as visual_capture_017 and
captures day/sunset/night PNG files in `user://visual_atmosphere/`, logging actual
draw calls, primitives, process/physics CPU-monitor times and rendered frame wait
times. The local execution environment has no Vulkan rendering device or Xvfb.
Actual CI Vulkan results and physical POCO X6 Pro FPS are not claimed here.
