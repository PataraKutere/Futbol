# 0.18.0 — Rakibe göre destek ve takım planı

The previous identity model differentiated the teams' own style, fatigue and
score margin. The new policy also reads the opposing style, without changing
career identity, match rules, ball physics or manual controls.

- vs high press: activate connected support when pressure reaches 5.2 m
  rather than 3.4 m; nearby viable helpers create recycle and forward/opposite
  passing angles.
- vs low block: expand the real attacking winger assignment; normal touchline
  and offside clamps remain in effect.
- vs counter: keep central and far-side defensive players deeper; late trailing
  sides can commit more support, and protecting sides conserve routine sprinting.
- vs wide play: widen the defensive anchor used by both marking assignment and
  movement.
- Score context adjusts the second support angle, and near-duplicate routes are
  rejected. A candidate's physical travel, lane clearance, spacing, fatigue and
  position role affect the selection. A useful old assignment receives a small
  continuity bonus. The plan refreshes at 10 Hz, with no extra nodes or
  per-frame pathfinding. Manual user, keepers, dismissed/disabled players and
  central rest-defence players are never reassigned as attacking helpers.
- Transient support assignments clear on restart, possession or intended
  receiver change, dismissal and pressure release. Actual release/receive
  decisions still check normal passing risk, arrival and offside legality.
- Neutral non-career balanced reference fixture retains its existing policy.

Verification: `tests/rival_support_0180.gd` instantiates the real match and
demonstrates two distinct support assignments, actual player movement, earlier
support against high press, wider winger targets against low block and deeper
centre-back targets against a counter rival, including cache, reset and manual
control assertions. The legacy team identity, team AI, rival context and
goal-side defensive regression tests are retained. Physical mobile frame time is
not claimed from headless tests.
