# Weekly training repair

The weekly four-mode physical training remains the existing real rigid-body and character controller course. The save ticket, physical gate/goal bounds, six attempts, 60-second maximum, nine-second movement legs, skill contact rules, and XP thresholds have not changed.

Concrete problems fixed:
- Four-metre aim line previously ended well short of the 8–15m pass targets and 14m shooting goal. Now extends to current gate depth; clearly numbered/side-labelled target and projected directional line. Shots have a separate estimated flight trajectory and height marker, using the same delivery step and current slider values; actual rigid-body crossing remains authoritative. No auto-aim, auto-shot or auto-score.
- Right-side action/quit buttons were inside scrolling content and could clip on 20:9. Action footer is fixed; instruction/slider body can scroll independently, so the button cannot disappear.
- Sprint direction and action controls were both on the right and sprint lacked genuine multi-touch ownership. Both movement drills now use a separate left-hand eight-way pad with drag/release support, right-hand action/depar buttons; independent finger ownership through touch release. Action touch release cannot arm a second emulated click. Focus loss clears movement and sprint. No input held across station resets.
- Display actual sprint speed/required speed and stationary balance progress; dribble has clear cone, active gate, route and skill-contact feedback. Mode-specific camera frames the existing facility and real task targets. Last result freezes the ball and disables sprint.

Verification in actual career scene:
- `tests/weekly_training_220_live.gd`: 155/155. Uses pixel-position mouse clicks for career buttons, sliders and actions and screen touch/drag IDs for movement/skill/sprint. On four separate real league weeks, each drill scored 5 genuine targets and one genuine missed attempt (total 20/24; exactly 100 XP including actual level-up remainder). Shooting prediction error across five successful shots: 0.00084–0.00547m at actual measured ball crossing. Timeout, duplicate ticket rejection, wallet/profile preservation and actual return checked. Existing tests 87/87 facility, 34/34 weekly pass, 41/41 weekly shot/sprint, 66/66 dribble retain all previous thresholds.
- Software headless and optional Vulkan captures are not a physical POCO X6 Pro touch or FPS test.
