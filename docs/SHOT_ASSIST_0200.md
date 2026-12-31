# 0.20 — İsteğe bağlı şut yardımı

The independent shot preference applies only to the user's normal open-play
shot. **Kapalı** preserves the existing 0.19 shot direction/impulse path
exactly, including its historical baseline correction. The new opt-in modes
replace that baseline correction with a bounded, explicitly aimed ray:

- **Az**: near-post nudge at most 2.2 degrees (goal-plane margin 0.55 m).
- **Normal**: near-post nudge at most 4.8 degrees (margin 1.25 m).
- The raw camera-plane ray must already select the goal vicinity: at most
  30 m to the goal and within the existing 25-degree goal cone. An already
  inside-goal target, full-strength joystick (>= 0.80), wide deliberate miss,
  sideways/backward input, or airborne contact is not corrected.
- The nearest same-side goal pocket is the sole candidate. No goalkeeper
  position search, dodging a defender, fabricated pass, goal or kick. Both
  the intended and adjusted outfield lanes must be clear.
- Shot, power, lift, spin, technique, skill-dependent contact and existing
  goalkeeper/referee behavior remain independent. The new direction-only
  correction preserves the manual contact calculation, not perfect accuracy.

Touch/key input records the actual world-space ray on release. The two-finger
lift ordering admits only the last real world ray from the preceding 120 ms
while the shot finger is still held. A new gesture or input reset clears that
fallback. The opted-in shot level is snapshotted when queued; accepted timed
contact preserves the chosen ray as the ball moves, without selecting a new
goal location. The old disabled input and windup path remains unchanged.

Verification: `tests/shot_assist_0200.gd` tests physical shot windup/release, all
five field techniques at both tiers, exact legacy direction, capped intent,
actual defender veto, keeper-independence, scan-free misses, camera rotation
between finger releases and before physics dispatch, buffer preference changes,
contact-point drift and loss of possession. Completed both fixed render-loop
rates (60 and 120) with the game's real 60 Hz physics. This is not a benchmark
of a physical phone or a claim of guaranteed scoring.
