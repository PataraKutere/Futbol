# 0.20 — Curved pressure, legitimate duels and goalkeeper angles

- Career AI primary defenders now use a bounded shoulder route when chasing
  from the rear if the established reachable goal-side interceptor is absent.
  The route curves progressively ahead after lateral separation; it never
  relocates the athlete or ball. A nearby credible forward-pass recipient can
  define a real shadow-screen point on the pass corridor. The lane is
  reevaluated at 10 Hz, with a remembered flank to prevent zig-zag. Far runners,
  dead/airborne balls, close contacts and established goal-side stations retain
  the existing movement and contact mechanics.
- The user's held pressure button follows that approach while the stick is
  neutral; a deliberate strong stick is returned unchanged. The independent
  ball-chase/tackle buttons are not replaced.
- On a real fast standing toe contact that is already ruled clean but
  unsecured, the career defender can use the existing bounded separating
  clearance direction to avoid a nearby opponent. The original boot-contact,
  ownership, whistling and card decisions remain authoritative.
- An uncovered near-goal dribbler leads the AI keeper to a real point along
  the goal-to-ball ray, narrowing the angle. A goal-side defender, distant
  attacker, wrong facing or loose/airborne situation cancels the approach.
  The goalkeeper does not dive from afar; all existing touch/reach/roll,
  save/miss and goal-line rules remain. The plan stays at least 2 m behind
  a controlled ball.
- A proved AI keeper parry can choose a small alternate glove-angle direction
  (up to 0.33 radians) if the original loose-ball lane is occupied. It retains
  dissipative energy behavior and never redirects toward the goal. Secured
  catches, verified safe corner parries, and the manual keeper are unchanged.

Real career scene fixture, `tests/arc_press_keeper_0200.gd`: 39/39. Measured
defender lateral route 1.79 m; front/flank reached, no fictitious possession
change. An uncovered keeper at z=-50 physically reached z=-47.98 after 35
physics ticks; planned z=-46.41 vs original normal target z=-49.36. The real
19 m/s follow-on shot resolved as one save or goal, never both. Real standing
toe contact left loose ball without teleport/card. Low (0.12 m) and high
(1.35 m) actual parries produced damped outgoing velocities away from the
occupied lane, no duplicated saves or fabricated score. These are controlled
physical tests, not a measured live mobile performance or universal save rate.

All legacy test thresholds are unchanged. Scoped career AI behaviors leave
neutral benchmark fixtures unchanged.
