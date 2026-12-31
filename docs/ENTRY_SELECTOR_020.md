# 0.20 – focused career selection and independent settings

The opening screen now shows only EDO/version, Ayarlar, explanatory heading,
and three readable career slots. Existing occupied slots display actual saved
name, role, GEN, level, club badge/name, career stage and XP. The primary
Continue/New Career button remains a large mint touch target. Reset remains a
secondary, clearly named destructive action; only the explicit confirm handler
erases the selected career, profile and its unfinished match. The confirmation
names the player/slot, warns irreversibility, and focuses Cancel by default.
Nothing is deleted on entry, opening settings, opening the dialog or cancel.

All preferences have one permanent modal-only widget (no hidden duplicate in
the slot list, no opening/closing reparent). Existing touch size/layout,
feel, duration, atmosphere, camera, FPS, MSAA, guide and save-free first-touch
lab are retained. The modal groups Settings into Controls, Target Assist,
Match, Graphics/Performance, and Help/Test. Wide layout uses two columns;
smaller landscape viewport stacks vertically with touch-safe scrolling. The
control layout editor remains a dedicated header shortcut. Separate PAS, ORTA
and ŞUT selectors use shared preference keys pass/cross/shot and exact values
Kapalı (0), Az (1), Normal (2). The stored settings are independent. Missing
or malformed preferences preserve the manual default. A failed preference write
reverts the displayed value and shows an error instead of pretending success.

The main menu still uses only its existing lightweight stadium image (no
loaded match, 3D preview or heavy blur). No new asset, save schema or gameplay
build/export change was needed. Overlay guards prevent opening/resetting hidden
slots behind settings.

Local headless actual UI tests:
- Entry cards 38/38; settings modal 48/48 (16:9, 20:9, 900×460, 700×400;
  actual settings button click, modal focus/back, all controls reachable,
  separate assist and existing options persist, failed writes roll back).
- HUD release polish 28/28; duration 30/30; render FPS preference 21/21;
  graphics preference 12/12; first-touch lab 7/7; atmosphere 55/55;
  touch layout 47/47; camera presentation 33/33; HUD profiles and
  ergonomics passed with 0 failures.
- Existing tests now open the actual modal rather than requiring removed footer
  widgets. Touch target and scroll checks, preference propagation, old save
  hashes, threaded scene transitions and existing physics/FPS gates remain.
- Existing 1920×1080 entry and 1280×576 / 1280×720 real Vulkan capture scripts
  remain in CI; no local Vulkan ICD. Render proof expected 50/50 settings
  including the two existing actual framebuffer captures. No physical-device
  performance claim, APK production or release performed.
