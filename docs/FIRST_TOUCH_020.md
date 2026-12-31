# Controlled aerial first touch and real follow-up contact

Grounded receiving remains the existing measured boot-contact/skill/pressure profile, with directional camera-space cushion and 180ms guidance ramp. Existing shield exposure, actual lateral capsule contact and planted dribble mechanics are not retuned. Pass and shot delivery speed, rules, career schemas and AI reception are unchanged.

Previously chest and thigh reception used fixed momentum retention (13% and 20%) and fixed quality .85, independent of player stats, speed or pressure. Now the controlled player retains a bounded 10–54% of relative horizontal momentum using incoming pace, approach angle, body contact offset, opponent clearance, dribble rating and fatigue. The actual current camera-projected analog may redirect a fraction of retained momentum but cannot generate more than that momentum. Contact still requires the original narrow descending-ball body geometry in the 0.62–1.53m height window. A noninterruptible higher-priority pose cannot produce a hidden receiving impulse.

An aerial body touch remains a free-ball event. If it subsequently reaches the player's foot, the same swept boot-contact envelope and ordinary momentum cushion/settlement take over; broad body proximity alone cannot complete a chest drop. If the ball escapes there is no forced recovery or completed pass. The actual contact impulse stays synchronized with the animation bridge's once-per-action impact; whistle/possession loss still cancel buffered windups.

## Measured fixed-60 physics
At 19 m/s horizontal incoming, 2 m/s downward, with the same nearby opponent:
- Chest rating 35/60/99 retained measured horizontal speeds 6.20/5.21/3.66 m/s.
- Thigh rating 35/60/99: 7.53/6.53/4.98 m/s.
- Rating60 unpressured chest 4.52 m/s; manual right input produced (1.55, 0, 2.86) m/s rather than a snap to a direction.
- A 7 m/s chest delivery to rating99 physically descended and reached a second real boot contact, while a 19 m/s chest delivery to rating35 overshot and remained unclaimed. Only the former increments completed passes.
- Actual direct and glancing contact, unreachable height/side, repeated-body-contact rejection, noninterruptible shooting and released interrupt window, grounded settlement, and lost-ball-before-impact all exercised.

Tests run on host Godot 4.8, fixed 60Hz physics, at 60 and 120 render cadences. They are not POCO on-device measurements.
