# EDO 0.14.7 — real Turkish club identity

The existing 13 immutable database keys are preserved, as are 14-round custom league fixtures and transfer requirements. These are game-generated competitions, not official real standings.

Academy: Altınordu, Gençlerbirliği, İstanbulspor.
Professional progression: Kasımpaşa, Beşiktaş, Galatasaray.
Opponents: Fenerbahçe, Göztepe, Trabzonspor, Konyaspor, Samsunspor, Bursaspor, Adana Demirspor.

Actual crest artwork included: Altınordu, Beşiktaş, Galatasaray (base club crest, not a current title-star rendering). Türkiye uses the actual national flag, not a fabricated federation crest. Ten other clubs have no verified redistributable current crest and display plain names/abbreviations and colors instead. No synthetic badge substitutes. See assets/club_identity/sources.json for actual authorship/reference, copyright status and hash.

Career slots, dashboard and scoreboard use the stable identity keys; legacy cup resume display resolves the actual club without changing saved match statistics. National matches use the country ID, not contracted club. No endorsement or affiliation implied. The Android package and internal Godot user data name remain unchanged.

Tests: club identity 40/40; entry 31/31; career dashboard added crest and missing art checks; existing scoreboard and microcard behavior preserved. Headless fixed-FPS entry test yields 2 ms per frame to allow the genuinely threaded scene loader to execute; the original 600-frame bound and route/no-overlay requirements remain.
