# EDO 1.0.0 acceptance gates

Starting source: GitHub PataraKutere/Futbol main, 28f6697d9191a5eedf819d0abf3335122abf6abb.

## Integrated changes and evidence

* Delivery: measured 5, 10, 20, 30, and 40 m automatic shots actually cross the goal plane in the legal mouth; manual directions and power remain independent, and pressure/skill affect speed. Distinct charged pass ranges select the open 8 m or 27 m receiver. Moving wide-cross prediction uses real flight and keeps one receiver through the kick contact, instead of assuming a fixed 280 ms lead.
* Rules: take the actual swept whole-ball intersection for both touchline and goal line, preserving first-boundary priority and correct restart spots. Collision and save-data validation cannot manufacture cards. Existing physical foul, card, offside and restart regressions remain required.
* Motion: continuously blend defensive tackles, slides and aerial actions into locomotion. Weighted forehead reaches the physical header proxy within 10 cm during eligible contact. Two additional cached shared body builds vary silhouettes without adding draw surfaces. Turf clump normals are continuous and use no additional texture reads. Vulkan captures use the production weighted rig; frozen pose fixtures do not represent live goals.
* Career: optional backwards-compatible age and retirement fields; season-based development and age-dependent effective athletic ability, complete season archives, explicit optional retirement and final age-40 season, three isolated slots. A full 25-season real career lifecycle drives 350 league appearances, earnings, contract updates and reloads; its terminal state cannot continue playing. Skipped reserve weeks simulate only the league, not player statistics.
* Mobile: preserve existing explicitly selected assist modes and manual default for legacy slots; only shot offers an independent automatic aim mode. Capture heading, strength and style per touch, quarantine interrupted gestures and map physical safe-area insets. Menu controls preserve 20:9 and 16:9. Held HUD redraws remain bounded to 60 Hz even at higher display caps. Existing adaptive frame work and actual physics cadence gates are retained.

## Release gating

All existing regression thresholds remain active; new targeted fixtures run at 60 and 120 sampling rates where appropriate. Five deterministic 4-minute match gates must complete with valid manual directions before the full suite, pinned match-flow runs, 6-minute match checks, actual software Vulkan render gates, and final Android signing/export. No intermediate APK is authorized. The one final binary has Android versionCode 79, unchanged application id and signing identity, ARM64 only, and no project-data encryption. The public repository uses an encrypted transfer envelope only; the owner receives the original signed unencrypted APK privately.

A software/headless or software Vulkan result is not a measurement of POCO X6 Pro sustained 60/120 FPS, thermals or real touchscreen latency. Those physical measurements are not claimed. Statistical targets are not enforced by adding fabricated whistles, goals or other events; reports count actual play.
