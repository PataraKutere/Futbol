# 0.14.6 — broadcast-style menu and career dashboard

User reference: full-screen night stadium, dark navy translucent cards with cyan/green accents. Original editable Godot layout, actual dynamic inputs, no screenshot used as an interface.

- Entry: independent header title, version and FPS limit, settings section, three numbered career save cards, per-slot real club/player/overall/level/XP state, continue/reset/new career buttons. Existing reset confirmation, touch size, feel, next-match duration, atmosphere, MSAA, guide and experimental laboratory retained.
- Career: equal-width three-column player/club/performance view with responsive narrow stacking and fixed header navigation. Actual data and a single cached 256 px player portrait; match, training, league, transfer and career navigation remain functional.
- Shared offline texture: original stadium scene authored with native Blender geometry and lighting. Artist/source: project-generated; no third-party image files. Reproduce with `MENU_STADIUM_PNG=/tmp/menu.png blender -b --python tools/render_menu_stadium.py`, then encode source PNG to WebP quality 84. Runtime loads only 1280×720 WebP (~113 KiB); no real-time blur, extra 3D stadium, or network.
- Brand settings decoupled from internal project identity to keep existing user:// and Android package identifiers. User selected EDO (En Değerli Oyuncu). Android label and original classic/adaptive launcher icons configured while internal FUTBOL name and package ID remain stable.
- New validation: 29/29 entry and 47/47 career layout/save checks across tested landscape sizes. Existing menu/career regression tests untouched. CI captures actual 1080p UI from isolated synthetic fixtures, no real user save files.
