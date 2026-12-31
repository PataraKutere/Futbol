# EDO 0.18.0 – stadium venue identity

Original stylized stands rather than recreations of real-world stadium architecture.
The eight-team league already provides a real home/away fixture flag. The host now
selects the seat shells, architecture fascia, crowd home colors, density and seat
stripe arrangement. The visiting team has a compact dedicated supporter sector.
Neutral club cup and international games split their fans instead of inventing a
home fixture. National team color identities use the existing competition colors.
Local academies have a noticeably smaller gathering. Unknown/legacy training
fixtures retain the previous neutral presentation.

- 16 club color-pair profiles, 3 seat patterns; same stadium geometry layout, no
  extra downloads or artwork assets.
- Three pre-existing detail MultiMeshes and exactly three seat-color batches;
  no per-person nodes, extra collisions, shadows, per-tick crowd updates or
  match RNG consumption.
- Day/sunset/night lighting is unchanged and still darkens bowl materials only.
  The player, ball, physics, tuning, score and career records are untouched.
- Benchmark, same actual match scene: neutral 1370 spectators / 28,980 detail
  triangles; Galatasaray home 1370 / 28,980; scheduled away 1320 / 28,080;
  Kayışdağı academy 879 / 20,142. These are geometry counts, not phone FPS.

Headless: stadium_venue_018 90/90, stadium_atmosphere 55/55, stadium_detail 12/12.
Optional actual-render test: run the venue test with Xvfb/physical Vulkan display,
`--rendering-method mobile --rendering-driver vulkan --resolution 1280x720 -- --render-proof`.
It compares same-mode full framebuffer draw-call totals in paired **identical career fixtures** with only venue theming enabled/disabled (scene default enabled). The earlier friendly baseline had a different HUD and kits, so its 105 draws were not comparable to 109 draws in career matches. Each paired match has identical career/session, seeded RNG, athlete kits/positions, ball, score, tactics and camera; rigid-body and child processing are frozen during the visual test. The previous +2 maximum overhead gate is unchanged. The rendered suite now requires 108/108 checks. The local development environment has no X server; mobile Vulkan
and physical POCO X6 Pro FPS need CI/device verification.
