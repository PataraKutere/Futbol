# EDO 0.20 — Kariyerim dashboard polish

The existing career screen remains a three-column read-only summary over the
stadium scene. No additional assets, blur shader, or new career file fields.

- Six header buttons use a minimum 72×44 logical hit area. Özet/Antrenman/
  Günlük/Lig show one selected glass tab, synchronized with scrolling.
  Shortcuts jump to actual section headings, not the bottom of tall sections.
  Futbolcum and Kariyer seç retain their original scene navigation.
- Safe-area margins are recalculated on viewport resize; smaller layouts wrap
  or stack rather than overflowing. Long player/club names use ellipsis and
  preserve full text for the tooltip.
- GEN is 36px, player name 20px; the match grade is 40px, team score 25px.
  The grade explicitly shows /10 beside it. The central match CTA is 52px tall.
- A first match not yet played displays "İlk maç bekleniyor"; an unused
  substitute sees the real team score and "Süre almadın", without an invented
  player grade. A completed match with no passes attempted displays a dash
  rather than 0/0. Real pass numbers, goals, assists, coach notes and role/XP
  details remain. A legacy rating without duration displays the saved grade
  with unknown minutes, not invented play time.
- Existing career schema, progression and navigation actions are unchanged.

Regression: `tests/career_dashboard_0200.gd` verifies real viewport pointer
routing, active selection, section headings and unplayed/played/legacy
records at both 1280×576 (20:9) and 1280×720 (16:9). The optional
`--render-proof` variant requires a real graphics rendering device, validates
nonblank pixel output, and writes screenshots under
`user://visual_career_dashboard_0200/` for CI evidence only. Headless local
tests do not constitute physical-device Vulkan/FPS measurement.
