# Five original stylized athlete appearance templates

These are artistic approximations informed by publicly recognizable features, not scans, copyrighted photographs, verified facial measurements or commercial game assets. All body geometry originates from the existing CC0 MakeHuman athlete and original procedural surfaces. The 14-bone rig, weights, kit surfaces, jersey numbers and physics remain intact. Height/weight/profile selection continues to determine physical dimensions as before; no preset grants hidden gameplay attributes.

| Face | Suggested hair | Skin | Hair color | Beard | Visual direction |
|---|---:|---:|---:|---:|---|
| 3 Arda Turan | 4 | 0 | 0 | 3 | broader cheeks/jaw, brushed short dark hair, connected beard |
| 4 Victor Osimhen | 5 | 3 | 3 | 1 | longer narrow face, textured blond high top/dark fade |
| 5 Kylian Mbappé | 6 | 1 | 0 | 1 | compact oval face, fitted tight buzz fade |
| 6 Lionel Messi | 7 | 2 | 1 | 3 | compact narrow jaw, side-part brown hair, connected beard |
| 7 Cristiano Ronaldo | 1 | 0 | 0 | 1 | narrower cheek and angular jaw, swept dark forelock |

Legacy face 0–2, hair 0–3 and hair color 0–2 retain their original visuals. Hair color 3 is blond. Beard 0 defaults to legacy automatic, 1 explicitly clean, 2 stubble, 3 connected short beard. A dyed blond top does not bleach facial hair. The actual shared weighted mesh's lower face is locally morphed once per template, preserving geometry outside the face and all weights/UV/index arrays. Normals are reprojected by local derivatives; normal/tangent repacking on unchanged surfaces stays within 0.0002. The same existing five weighted surfaces and max one hair surface remain; no facial attachment or additional shadow draw. Cache stores at most five new body variants and four new hair variants.

Test: `godot --headless --fixed-fps 60 --script res://tests/athlete_templates.gd`. Optional real Mobile Vulkan visual capture: `xvfb-run -a -s '-screen 0 1280x720x24' godot --rendering-method mobile --rendering-driver vulkan --resolution 1280x720 --script res://tests/visual_capture_athlete_templates.gd`; this writes an actual Godot close-up to user://visual_athlete_templates, not a physical device benchmark.
