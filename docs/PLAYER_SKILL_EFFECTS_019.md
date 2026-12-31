# EDO 0.19 — controlled player's actual career skill progression

The existing career path is correct: Profile base + Career training (and existing injury/composure effects) become the actual match Player.identity; Player.skill maps rating 60 to 1.0. This package uses that value at existing real contacts. No save schema, permanent stats, AI tactics, boot reach, launch drag, game rules, receiver choice or locked tuning changed.

- Ground passing: map the full legal 35–99 attribute range onto the existing 0.90–1.15 launch-quality envelope instead of saturating both ends early. A weaker player under real nearby pressure loses additional weight at an awkward angle/fatigue. The same speed model predicts the selected runner's meeting point; manual cone, free-space cap, max 23 m/s and held-pass +1.30 m/s cap are intact. No forced interception, teleport, or new aim error on passes. Low, neutral and high free ray passes all remain recoverable.
- Lofted manual pass/cross: the actual flight duration changes with pass technique, keeping requested landing and existing ballistic forecast. A stronger foot can deliver a quicker ball without changing the chosen sector.
- Shots: normal shot already used the rating; GÜÇ previously replaced it with fixed power, AŞIRT used fixed flight time. Both now use the actual attribute, bounded by the existing kick speed limit. Existing neutral shot direction and precision remain exact. The weak player's additional tiny (max 4° including reference) contact error depends on measured body alignment, side pressure, lean and fatigue, not a new random roll or goal-coordinate override. The protected direction and actual measured goal-plane crossing are tested.
- First touch: weaker technical control retains more of the incoming physical momentum on a fast/pressured boot contact. Stronger control cushions more, with the established reach and one-impulse settlement preserved; dribble skill's existing stamina, recovery and directed correction now have explicit same-input career tests.
- Production changes only for the controlled athlete. Reference 60 is unchanged, and spacing/pressure query is once per relevant low-rated solver, not per flight iteration. No extra assets.

## Real Godot 4.8 physical tests

All three fixtures load the **same saved base 35** pass/shot/dribble plus saved career training 0,25,64, giving actual ratings 35,60,99. Same input, power, geometry and initial velocities; no keeper or opposing AI decisions in the isolated shot flight measurements. Save bytes remain unchanged.

| Actual result | 35 | 60 | 99 |
|---|---:|---:|---:|
| 5m ground launch m/s / time s | 9.04 / 0.617 | 10.05 / 0.550 | 11.56 / 0.467 |
| 10m ground launch m/s / time s | 12.53 / 0.917 | 13.93 / 0.800 | 16.02 / 0.683 |
| 20m ground launch m/s / time s | 16.10 / 1.517 | 17.90 / 1.333 | 20.58 / 1.117 |
| 30m ground launch m/s / time s | 18.36 / 2.133 | 20.41 / 1.850 | 22.94 / 1.583 |
| 20m actual moving receiver swept gap m | .019 | .005 | .003 |
| 20m actual crossing defender scenario | Intercepted | Received | Received |
| 20m pressured pass launch m/s | 15.06 | 17.90 | 20.58 |
| Recipient-free directional rolling travel m | 13.36 | 13.36 | 13.36 |
| Lofted LOB launch m/s / landing error m | 13.83 / 1.76 | 15.48 / 1.54 | 16.82 / 1.58 |
| Curved ORTA launch m/s / landing error m | 18.92 / .11 | 20.97 / .12 | 22.63 / .18 |
| NORMAL pressured shot horizontal launch m/s | 17.56 | 23.75 | 28.78 |
| NORMAL actual goal-plane miss m / angle deg | .845 / 2.48° | .097 / .286° | 0 / 0° |
| GÜÇ actual horizontal launch m/s | 21.80 | 27.20 | 28.78 |
| AŞIRT actual horizontal launch m/s | 12.02 | 13.46 | 14.63 |
| 18m/s pressured receive residual forward m/s | 1.64 | .68 | -.44 |
| 23m/s actual attempted reception | Ball free | Controlled | Controlled |
| Same real tight dribble direction error deg | 56.93° | 45.54° | 30.62° |
| Same real tight dribble recovery s | .948 | .813 | .650 |

The 35-rated pass hits the actual crossing defender's boot at .888m; the same defender misses the 60 and 99 deliveries, which reach the intended teammate's contact zone. These are actual physics contacts, not counter quotas or random stat wins. Ground and aerial travel measurements disable ownership only to measure the geometric flight; live interception, receive, dribble and career tests exercise real ownership. The 99-rated 20m arrival speed is 15.53 m/s; its actual launch remains below the 23 m/s cap at all measured distances, and held delivery remains within the existing increment cap.

New `player_skill_effects_019.gd` 221/221; previous TUNING_LOCK 33/33, DRIVEN_PASS 113/113, PLAYER_CONTACT_FEEL_018 62/62, RECEIVE_VARIATION_0150 63/63, DRIBBLE_SKILL 87/87, PASS_DIRECTION_0141 135/135, FIRST_TOUCH 17/17, RECEIVE_SPACE 6/6. Real device FPS and user match feel are not measured by headless physics tests.

### Live pass profile contract (CI regression fix)

The old live-flight fixture called `ground_pass_speed(distance, player.skill("pass"))`, treating a raw career multiplier as an already-resolved rolling launch quality. At non-neutral 42/78 this was the legacy expectation, not the 0.19 contact-speed model. It produced two failed actual-launch comparisons despite the actor solver and the physical launch agreeing. The generic API is intentionally unchanged: low-level explicit-strength and AI callers may use the locked raw launch ratio, while the real athlete's predictor uses `pass_speed_for_actor` and `pass_intercept_plan`. The delayed non-predictive windup's explicit pace ratio and release recalculation now also use the same actor API at both endpoints; predictive passes continue solving at contact.

The updated test computes the expected 42/78 launch independently from the 35–60–99 rating mapping and locked rolling equation, before release. It checks the production actor result, receiver plan speed/time, actual ball first tick, actual arrival time/speed and moving receiver boot contact. Neutral 60 is additionally compared to the exact old raw reference. Two independent delayed passes verify the actual contact speed after the receiver moves and pressure arrives mid-windup. Unchanged tolerances: actual launch ±0.18 m/s; actual travel vs estimator ±0.20 s; original travel time windows; original arrival 6–17 m/s; original recipient gap ≤1.18 m. The original 112 checks are retained, with 64 extra checks.

At 20m, 42: mathematical/actor launch 16.65665 m/s, first physical tick 16.60639 m/s; 78: mathematical/actor 19.19160 m/s, first physical tick 19.13712 m/s. Delayed weighted pass after target movement/contact pressure: 42 expected 15.24536, measured 15.19745; 78 expected 18.42666, measured 18.37345 m/s. Both fixed render 60 and 120 runs pass 176/176 with identical flight measurements. No ball tuning or career stat change.
