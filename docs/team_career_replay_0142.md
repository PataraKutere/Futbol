# FUTBOL 0.14.2

Base: 0.14.1 (27b023e). This release extends the existing Godot 4.8 Mobile Vulkan Android ARM64 match, without replacing the physical rolling pass profile or weakening regression gates.

1. **Intelligent teammates:** in-possession support calls and connected outlets; safe, requested passes through the same timed physical kick; one-two exchange counted only after the two actual contacts. No AI override of the controlled athlete.
2. **Club identity:** stable club-specific short-passing, counter, pressing and other team styles; tactical shape and release choices depend on style and match state. Existing resume snapshots retain tactics.
3. **Referee:** actual full-ball boundary and contact-based decisions, release-time offside snapshot, contact-severity cards and true second-yellow/direct dismissal. The fixed save roster is retained; only active players participate. Actual event reports, no statistical quotas.
4. **Career:** nine role-dependent coach targets, measured active-tick positional form, selection competition against the coach's explicit benchmark, and season-form-based transfer opportunities. New evidence is optional in old career saves; legacy logic remains until enough matches are observed.
5. **Replay:** a four-second maximum, 12 Hz bounded ring of actual ball and athlete rig transforms/bones; an optional TEKRAR control at a stoppage or final whistle opens a render-only replay with a separate camera. The timer, score, career state and physical positions stay unchanged; skipping restores the live view. No extra ghost rig allocated during play, no automatic replay interruption.

The synthetic one-athlete match policy, fixed fixtures and software Vulkan renders are automated validation, not physical POCO X6 Pro FPS or human gameplay. No claim that natural event counts have reached real-world targets; see measured match report.
