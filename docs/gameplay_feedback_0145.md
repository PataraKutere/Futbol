# 0.14.5 — match feedback corrections

All five user feedback items implemented in the match entry path:
* AI free kicks choose physically forecast-clear direct shots, receiver-targeted crosses or safe pass outlets according to line, range and opponent positions. Indirect offside restart never direct shot. No fake goal counter.
* Non-takers move before the restart with normal physical drive and legal positioning; a friendly non-taker has a dedicated joystick in set-piece HUD. Ball remains frozen until actual kick; restarts preserve ownership and boundaries.
* A narrow grounded keeper correction removes the double penalty for well-aligned direct body contact. 96 physically rolled shots across both teams: 80 corner shots 47→56 saves (33→24 goals); center 16/16. Other high/air and marginal stretches unchanged.
* Three redundant mini defense pills replaced by separate hold-to-pursue TOPA KOŞ; live ball possession on either team and loose ball, disabled during personal ownership, manual joystick priority and no automatic tackle. Original defensive action circles remain.
* AI raised shots choose a gravity/air-drag trajectory; actual descending foot volley and reachable head-height ball lead to physical contacts. No arbitrary impulse on unreachable, high, rising or offside balls. Fixture raised shot reaches goal plane at 1.563 m.

Regression: new restart 21/21, aerial 15/15, pursuit 34/34, grounded keeper 198/198. Combined 15 focused existing/new suites passed, unchanged fixed MATCH_FLOW 8/8. Career and signing identity remain compatible; physical handset FPS is not inferred.
