# EDO — repaired footballer tryout onboarding

The original creator automatically enabled agility the instant sprint expired
and also advanced from pass to shot without a separate ready action. Juggling
used a ball behind its forward-facing preview athlete and only a changing
button tint; repeated input could change tests before the player understood
what was happening.

## Real scene changes

- Five explicit, separate stage starts. A visible right-side instruction card
  explains each test and shows a live timing gauge (yellow marker = actual
  position, green band = actual accepted target interval). Juggling ball and
  ground marker are in front of the athlete; a short countdown gives time to
  read the explanation. Successful/early/late inputs give clear feedback.
- Native touch IDs, physical mouse and keyboard accept only one fresh press.
  Synthetic touch mouse events and key echo do not double count. A held,
  canceled or dragged readiness tap cannot activate. Every stage change
  requires all pointers released and 0.36 seconds quiet; continued spam
  extends the quiet interval. Ready/start/save use a complete new tap; actual
  timed actions sample touch-down. Sprint never automatically enters agility.
- Sprint remains an actual 8-second separate-tap exercise; visible runner
  moves with measured tap distance rather than snapping silently. Agility
  has distinct left/right targets with visible accepted zone, measured
  alignment, short inter-attempt feedback and timeout.
- The pass/shot target movement, flight durations, acceptance ranges and
  independent scoring formulas are unchanged. Existing juggling scoring
  formula is unchanged.
- Retry resets only the active exercise. Back can restore the unsaved original
  draft after confirmation. Skip requires separate confirmation; measured
  earlier attempts remain, and only remaining attempts get middle-equivalent
  scoring (not maxima or invented career matches). No file is written before
  explicit final save. Both profile and career slot paths must still match the
  original creator session. Existing careers keep the old edit-only path and
  saves/schema unchanged.
- Responsive safe-area margins, readable title/feedback and large action
  buttons fit 1280×576 and 1280×720. No additional artwork; the timing gauge
  is a lightweight custom 2D Control.

## Tests and actual capture

`tests/creator_onboarding_0210.gd`: **75/75** local headless. Test drives real
native ScreenTouch pointer down/up, synthetic mouse pair and keyboard echo;
mixed juggling 5/10, real pass and shot marker timing, held/repeat sprint,
separate agility start with 0 consumed attempts under spam, measured 6/8
agility after retry, confirmed skip/cancel/reset, actual profile save and
career scene launch, unchanged second slot. Both aspect-ratio layouts fit.
Old creator templates 189/189, entry cards 38/38 and smoke Failures:0.
The old smoke now explicitly waits the quiet interval and starts shot with
its own new press; all original skill-value checks are unchanged.

Run proof with `--fixed-fps 60 --rendering-method mobile --rendering-driver
vulkan --resolution 1280x720 --script res://tests/creator_onboarding_0210.gd
-- --render-proof` in a software Vulkan Xvfb session. This variant adds four
real pixel checks (79/79 expected), and captures the actual production screen:
`user://visual_creator_onboarding/01_juggling_instruction.png`,
`02_juggling_active.png`, `03_agility_ready.png`, `04_agility_active.png`.
All captures come from the live creator scenario at 1280×576, not generated
mockups. Physical device rendering/FPS is not measured by this test.
