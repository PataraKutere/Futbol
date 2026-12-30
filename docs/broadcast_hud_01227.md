# Broadcast HUD 0.12.27

The user-provided 1344 × 756 reference was inspected directly. The HUD is
implemented with actual Godot Control drawing, not screenshot pixels or a
flattened overlay. The horizontal radar, score plates, mini defensive pills,
large circular shot/sprint controls, analog ring, profile card and top-right
controls are anchored from safe insets and scaled to the live viewport.

* **Live values:** effective player identity/number/role/GEN and stamina,
  actual ball ownership, actual score and match clock/half; possession is
  accumulated from advancing simulation ticks where a team controls the ball
  (loose ball and stopped clock excluded), normalized across the controlled
  sample. No 50/50 sample before contact. Asterisks mean possession history
  before an older resumed save wasn't present. New resumes preserve these
  optional presentation-only seconds; AI/physics and legacy fields untouched.
* **Actual incoming pass:** the capsule comes from the current intended
  receiver and receive window or real match notice, not a representative label.
* **Measured performance:** current engine FPS and actual monotonic process
  interval, battery percentage only if the OS supplies a valid 0–100 value
  (otherwise —). The existing opt-in two-match probe remains functional.
* **Inputs:** exactly five circular normal buttons; the visible ORTA is one
  aerial action. Centrally it retains the existing physical lofted pass,
  from the wide attacking area it retains the existing held/swiped ORTA.
  The previous wide ARA PAS binding remains compatible. Mini defense pills
  dispatch the same existing BASKI/KAY/MÜDAHALE or keeper action only in
  defense; inactive pills do not leak touches. Existing gesture thresholds,
  simultaneous input, restart aim/contact/fire and action queue are preserved.
* **Theme:** shared 1px bordered StyleBoxFlat, #0F172A alpha day .86,
  sunset .80, night .78; atmosphere property is read only. No backdrop blur.
  Inter regular/bold (SIL OFL, included license; Latin/Turkish subset
  with system glyph fallback) are actual imported MSDF fonts.
  Original authored SVG icons remain individual lightweight vector textures.
* **CI validation:** `tests/visual_capture_027_hud.gd` requires a real
  rendering device (CI software Vulkan is valid visual proof only). It saves
  five actual 1920x1080 game framebuffer captures under
  `user://visual_027_hud/`, including identical camera with/without HUD
  to report draw-call delta. The incoming fixture uses an accepted physical
  pass, rather than a fabricated toast. No phone FPS conclusion from CI.
