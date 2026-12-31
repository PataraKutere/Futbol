# 0.19.0 goalkeeper and standing-contact refinement

The previous keeper response did shed incoming speed, but a diagonal
strike could still be sent almost straight back along its incoming vector
at high energy. Grounded parries also received unnecessary upward velocity.
Additionally the generic loose-ball ownership loop could claim an active
opponent shot for the AI goalkeeper before the actual save path or directly
after a genuine missed contact.

Changes:
- Directional energy damping on physical goalkeeper deflection, including
  the existing geometrically safe near-post corner trajectory. Hard reverse
  projection is bounded to 18% (22% on genuine high punch); total speed
  remains below incoming speed. Ordinary low deflections mostly roll;
  high punches and corners keep their existing physical exit opportunity.
  Deflections retain bounded residual angular spin rather than creating a
  new kick; no ball position is written.
- Lateral low-save tracking updates the existing arm within its reach as
  the goalkeeper's real body moves. A threat can be tracked just beyond a
  post only when the low shot's measured crossing is on goal. An actual
  extended low glove contact with margin gains reliability; high, marginal
  or late glove contacts and normal body stops retain their existing risk.
  The same seeded one-contact attempt still decides miss/save. Generic
  AI-keeper ownership cannot replace an incoming opponent-shot contact.
- Manually committed standing/slide tackle requires the actual directional
  boot segment, not the old broad body-radius sector. A fast relative
  ball at a genuine standing contact keeps damped tangential motion and
  separates as a loose ball for both the player and AI. Manageable touches
  still give legal control; body-first/rear referee logic is unchanged.

## Matched physical fixtures, Godot 4.8

The unmodified old `keeper_ground_0145.gd` runs 96 real rolling shots
across both goals, mirrored angles and four fixed seeds. Saves before/after:

| Launch angle/placement | 0.18 | 0.19 |
|--|--:|--:|
| Frontal, 9m, 23m/s, corner | 10/16 | 14/16 |
| Near-side diagonal, 23m/s | 10/16 | 10/16 |
| Far-side diagonal, 23m/s | 10/16 | 10/16 |
| Short difficult far-side, 25m/s | 10/16 | 10/16 |
| More distant corner, 20m/s | 16/16 | 16/16 |
| Central | 16/16 | 16/16 |

The low-corner subset therefore improves 56/80 to 60/80. Twenty true goals
remain, not a guaranteed perfect keeper. All 198 legacy checks pass.

The new physical `keeper_rebound_0190.gd` fixture matrix records 32 same-angle
keeper contacts with 28 parries (12 low, 12 high and four mid), mirrored
and both ends. Run with `-- --baseline` on the old source for comparison.

| Metric, actual next-tick ball velocity | Old | New |
|--|--:|--:|
| Severe reverse (>25% incoming projected backwards) | 8/28 | 0/28 |
| Maximum backwards projection | 47.18% | 17.95% |
| Mean retained planar speed | 48.30% | 40.09% |
| Mean vertical speed after low parry | +0.528m/s | -0.083m/s |

New matrix and actual active-shot route: 267/267 checks. It proves that an
actual rolling kick enters the keeper save route, and that a genuine
miss cannot be rescued by generic radius ownership. New `tackle_contact_0190`
test: 18/18, including a wide manual whiff, two 16m/s controlled-player
contested contacts (9.21 and 3.30m/s outgoing, respectively), normal
standing control, and an actual AI swept challenge. All use the actual
RigidBody; no score/restart is fabricated. Physical device feel and FPS
are not established by these headless tests.
