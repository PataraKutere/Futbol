# 0.20.0 optional directional cross assistance

This is a separate opt-in controlled-player ORTA action, never an automatic
shot target, team AI adjustment, set-piece change, power multiplier or
autopossession mechanic. Existing neutral analog already selects a teammate
using the original neutral fallback; the new assist deliberately does not
replace that established behavior.

| Mode | Maximum extra launch correction | Candidate landing cone |
|---|---:|---:|
| Kapalı | 0° | Original manual behavior |
| Az | 4° | ±14° of captured world heading |
| Normal | 8° | ±20° of captured world heading |

The assist applies only to a partial analog direction (post-deadzone
magnitude above 0.12 and below 0.82). Deliberate stronger analog, neutral
input, a free-space corridor, invalid/unreachable teammate, an offside or
dismissed athlete, and a landing outside the pitch all preserve the original
plan. The selected teammate's actual running velocity and attainable lead
are compared against the crossing's existing rigid-body flight. The correction
is angular only: original power, lift, spin and timing are unchanged. Driven
low crosses use the first requested-distance crossing rather than an
artificial airborne target. An airborne assisted cross stores the actual
flight destination for the normal receiving AI.

The preference and screen-to-pitch heading are captured at the queued
command. Once accepted, the selected launch angle, original angle and
recipient remain bound through the existing five-tick windup. If this athlete
leaves the corridor or is no longer physically eligible, release uses the
original captured ray with no replacement recipient. No steering continues
after contact. Opponents and the goalkeeper can still intercept.

## Verified in Godot 4.8

`godot --headless --fixed-fps 60 --script res://tests/cross_assist_0200.gd`
and the same at 120: **61/61 each**. The actual side-on touch captures a
partially deflected analog direction; changing camera, preference and
release availability preserves the queued intent. Real static and moving
receiver tests complete after actual physical travel/contact. An actual
rival and actual goalkeeper save also take assisted balls. No artificial
goal, event, or assigned possession.

Representative 23.5m cross with recipient 10° off the original ray:

| Mode | Measured angle correction | Landing-plan gap |
|---|---:|---:|
| Kapalı | 0° | 4.096m |
| Az | 3.600° | 2.623m |
| Normal | 6.500° | 1.435m |

Same baseline impulse strength, height and spin in all modes. Both real
curved cross fixtures fly ~22.8m, reach ~2.48m height and come within
0.75m of the predicted landing before the actual reception. A separate
same-scene differential probe across 4 crossing styles, two powers and
three analog states yielded **24/24 byte-identical rows** between
0.20.0 pre-change and the final Kapalı path: aim, target, power, loft,
spin, recipient and actual next-physics-tick velocity all unchanged.
Existing legacy tests passed: pass_direction 135/135, AI requested cross
19/19, timed kick 14/14, set-piece physics 15/15, gameplay regression 50/50,
AI aerial 15/15. These are host tests, not physical POCO performance claims.
