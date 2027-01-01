# EDO 2.2 visual upgrade

The actual main match scene remains unchanged; all changes are cosmetic.

- Original ground data uses the previously unused alpha channel for independently generated, periodically filtered irrigation/wear variation. The existing three texture tap sites are retained; the same 256x256 dimensions, derivative-based mip filtering, rule line coverage, and runoff layout remain. Olive tones and less blue-green saturation reduce the painted look.
- Stadium architecture uses the existing three batches and exact neutral triangle count (30,948). Eighteen tiny rear press-box mullions were replaced by pitch-facing structural fascia panels; no new instance, collision, light, or shadow pass. Authored spectator/architecture RGB is interpreted correctly for rendering; concrete, rail and glass are less glaring. Time-of-day ambient/key values are retuned while preserving the original key/fill topology and progressive dusk.
- Existing weighted body and attachment geometry is unchanged (22 athletes, 210,012 body triangles). Revised shorts/calf cloth drape, seam contrast, boot toe/heel counter roughness, and skin/eyelid shading are bound through existing shared materials, with no new surfaces, draw objects or texture samplers.
- No camera transforms, animation, gameplay, input, goal frame, collision or save data touched.

## Verification

Headless against actual production scene: new graphics checks 57/57 (imported alpha range, actual stadium batches/triangles, original 22 x 5 weighted surfaces, all light modes); existing terrain 12/12, stadium detail 13/13, venue 90/90, atmosphere 55/55, athlete 3D 202/202, athlete surface 35/35, render quality 30/30, mobile budget 7/7, camera clearance 115/115. No test thresholds altered.

Actual Mobile Vulkan before/after capture uses the same `tests/graphics_210_render.gd` and 1280x576 viewpoints; software llvmpipe timings are not POCO FPS or thermal results.
