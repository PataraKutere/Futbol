# 0.19.0 — Maç içi taktik evrimi

The 0.18.0 opponent-specific, fatigue- and score-aware support model remains.
Career matches now maintain a short-lived coach's formation plan for both
teams. Re-evaluate at 2 Hz, retain a new ordinary decision for 1.5 physical
seconds and use hysteresis near fatigue thresholds. Score and team identity
changes are recognized immediately. No new RNG, player identity or save key.

- Fresh high pressing clubs: higher front and midfield defensive line; tighter,
  bounded second-defender screen.
- Late deficit: fresh teams commit non-holding midfielders and only the
  ball-side flank defender; tired teams make smaller advances and conserve press.
  Centre-backs and the far fullback retain defensive cover.
- Late lead: wingers or second striker drop into the midfield block while one
  central forward remains a release outlet (4-5-1 style). The second defender
  keeps a deeper screen and routine pressing eases.
- Low block: more advanced non-holding midfield support.
- Counter opponent: the central holder and deep line stay behind the attack.
- Wide opponent: weak-side fullback tucks toward the centre in a real flank attack.
- Tired teams shift toward a compact, energy-conserving shape.

These offsets change actual off-ball movement targets via normal drive. The
existing keeper, manual user, intended receiver, wall run, press, goal-side
cover and dangerous set-piece logic have priority; all pitch and offside clamps
remain. No shooting, dribbling, tackling or referee constants were changed.

Evolution is automatically active for career matches. The non-career neutral
fixture remains a repeatable comparison. On match resume, the runtime plan
is derived from restored score/minute/fitness and club identity; old careers
and the saved identity remain untouched.

Verification: `tests/tactical_evolution_0190.gd` uses actual career entry and
match bodies, including player movement, tactical cache behavior, formation
phase transitions, legal targets and save-schema parity. The optional
`tests/tactical_evolution_match_probe.gd` runs paired fixed seed complete
physical matches. Set `FUTBOL_MATCH_SEED`, use `--baseline` to disable only
the evolution switch and `--counter` to select a counter rival. It reports
actual match totals, frame ownership, phase usage and measured mean teammate
depth; no fake events or phone FPS claims.
