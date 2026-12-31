# EDO 0.18.0 weighted-player movement polish

This presentation-only package preserves the existing 14-bone weighted athlete,
recorded CMU arm/strike motion, authoritative collision/ball impulses,
gameplay foot-contact clock, save format, and action interruption rules.

- A 150 ms time-normalized pivot load is derived from **actual world-space
  motion**, not camera/joystick direction. The body counterbalances laterally
  and lowers slightly; the recovering swing foot takes a wider step while
  existing stance IK remains authoritative.
- Accepted ground receptions and physical kicks record the opposing support
  boot's actual world point once. During the first 42% of follow-through,
  bounded two-link IK preserves the plant and releases progressively. An
  unreachable anchor, >0.70 rad direction twist, action transition, block,
  turnover, or whistle releases the visual constraint. No additional physical
  contact or root movement is introduced. Aerial trap/keeper poses retain
  their existing solver.
- Pass, shot and cross recovery gains contained shoulder/counterrotation;
  inside and outside foot shots turn in opposite directions. Existing
  CMU-derived kicking clips remain integrated and contact IK still owns the
  ball contact frame. Cancellation blends secondary joints, not ball timing.

## Real Godot test

`godot --headless --fixed-fps 60 --script res://tests/motion_polish_0180.gd`
and the same with `--fixed-fps 120`.

29 checks per run, including both directions on actual physics bodies,
weighted skeleton stance drift, same-frame toe/ball surface contact,
moving support plant, neutral recovery, mirrored kick torso displacement
and cancellation. On the current base the stance error on direction
change is approximately 5–7 mm; moving reception travels 49 mm while the
support anchor deviation is ~1.1 mm over three ticks. Physical frame
budget, thermals and the perceived animation on POCO X6 Pro are not
established by headless testing.
