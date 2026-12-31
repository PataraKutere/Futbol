# EDO 0.20 — high-speed direction changes and acceleration

The baseline `Player.drive` moved velocity toward the requested velocity but
turned the visible body toward the requested direction while momentum was still
travelling elsewhere. A fast 90° cut never slowed below 5.23 m/s from 7.4 m/s;
on a 180° turn the athlete could face over 120° away from its actual ground
trajectory while moving faster than 3 m/s.

The new short BRAKE → PLANT → DEPART states are part of the actual physical
velocity target, not an animation lock. They activate only for measured high
ground speed (5.25 m/s times speed skill), a strong requested direction, and
a sharp angle. The braking/plant window is angle-dependent and reduces target
speed before the ordinary acceleration resumes. Actual achieved travel keeps
high-speed body yaw aligned; near the plant the body can turn toward the new
heading. Releasing input or returning to the current travelling direction
cancels the turn immediately. Slide, kick/receive, header, wall, charging and
shielding action priorities bypass/interrupt the plan. The character still
uses its ordinary collision body, friction-independent velocity solver,
existing acceleration, skills, fatigue, and `move_and_slide`; no root motion
or top-speed boost. The legacy gameplay foot-contact clock is unchanged.

Achieved speed and positive acceleration distinguish walk/jog/stride/burst
and add a small visible forward take-off pose on the existing 14-bone skin.
The visual stance anchors stay world-grounded and all gameplay actions retain
their existing interruption behavior.

## A/B measured actual ground trajectories (60 physics Hz, 60 skills)

Same isolated CharacterBody3D and static pitch-ground collision, sprint from
rest to 7.4 m/s, then one sharp turn for 0.8 seconds. Yaw difference is measured
against achieved travel only while ground speed is at least 3 m/s. Time is to
actual new-axis velocity greater than 1 m/s, not button press animation time.

| Turn | Minimum speed before → after | Max high-speed yaw error before → after | New-axis >1 m/s before → after |
|---|---:|---:|---:|
| 90° | 5.23 → 4.58 m/s | 68.3° → 32.9° | 0.083 → 0.117 s |
| 120° | 3.70 → 3.15 m/s | 90.5° → 30.2° | 0.300 → 0.333 s |
| 180° | 0.050 → 0.050 m/s | 122.3° → <0.01° | 0.483 → 0.483 s |

Actual results at 120 physics Hz: 90° 0.125 s, 120° 0.325 s, 180° 0.483 s.
60/120 endpoint difference under 0.08 m; no extra reversal delay. 180° still
has to physically brake through zero, so its time is not a control dead zone.
Normal 55% analog jog 2.75 m/s, full normal stride 5.00 m/s, sprint 7.40 m/s;
at 19% starting stamina the sprint reaches 5.72 m/s. Rating 35/60/99 sprint
caps measured 5.735/7.400/9.997 m/s. No avatar or asset replacement.

## Regression

- `directional_movement_0200.gd`: 83/83 real trajectories, mirrored cuts,
  physical step bounds, weighted support anchors, 60/120 equivalence, pace,
  fatigue, immediate joystick change/release, whistle and actual tackle
  interruption, and blocked pitch-edge motion.
- Existing inertia 5/5, animation locomotion 24/24, motion polish 29/29,
  dribble 87/87, player-skills 221/221.
- All nine pinned unchanged MATCH_FLOW gates passed in this isolated branch.
  Controlled possession ranged 53.64–66.25%, shot totals 2–6, completed passes
  14–21; no thresholds were changed. These short flow checks aren't a full
  90-minute statistical balance or physical phone/FPS claim.
