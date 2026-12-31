# 0.18.0 runtime resource audit

0.17.0 signed APK was 31,276,096 bytes. Inspecting the actual ZIP found:
- 25,108,950 compressed bytes of ARM64 native engine and C++ runtime (80.3% of APK); these are required, not dead game assets.
- 42 developer telemetry JSONs in assets/docs, 2,428,222 raw bytes / 321,288 ZIP-compressed bytes. None are referenced by game runtime. The reports remain available in Git and in CI but are excluded from export.
- Four redundant icon source resources (two raster Android adaptive icon inputs and two SVG source artworks) exported again as imported game textures. Native Android icons are still generated directly from the unchanged configured input paths. Main app icon, all gameplay/UI assets, 13 private PNGs and 17 total badges are retained.

Actual Godot Android --export-pack (same local checkout/state, without personal crest pack in both runs) before: 5,246,180 bytes / 263 unique entries; after: 2,720,608 bytes / 213 entries. Removed exactly 42 report entries and 8 redundant icon/import entries (2,525,572 bytes, 48.1% of this resource-only PCK). This is NOT the proportion saved in the signed APK (APK compresses its entries independently).

Verified private badge pack still validates every PNG header/hash/decoded dimensions before activation. Only requested badges generate mipmaps/create a GPU texture; repeated requests share the existing texture. No changes to signed binary, crest bytes, or user saves. Former eager RGBA8+mipmap footprint estimate for 13 badges: ~4.52 MB, now avoided until those badges are actually requested. This is a storage-format estimate, not measured physical device RAM/FPS.
- New resource regression: 10/10 synthetic and 11/11 actual embedded, including atomic import, cached identity, lazy metadata and reload.
- Existing personal pack: 54/54, embedded badges 17/17, entry cards 34/34.
- Android workflow checks the real final APK for absent reports and redundant icon textures, plus required scenes, native icons and resources.
