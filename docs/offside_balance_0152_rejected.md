# FUTBOL 0.15.2 independent offside / depth-run candidate audit
Base: f593cd2bbd2dcd2f63e6a5d33324f23ea11bca8d, Godot 4.8, 6-minute actual headless matches, direction-test scripted user, identical seeds.
No remote pushes, no rule/snapshot relaxation, no fabricated event counters.

## Baseline: five matches, seeds 1415/1425/1435/1445/1455
Raw: /tmp/0152base-{seed}.log. All match and manual direction gates passed.
Actual calls 2, flags 9 (6 shot-only, 2 intended pass, 1 other teammate); 0.4 calls per match; 58 actual progressive passes, 878 open lane observations, 461 attempts/347 completed (75.27%), 100 shots, 21 goals, 34.67% loose time.

## A: restore erased legal start / timed depth target
Local 11eb48a35d579b3a9a77ad19c1f4e30dcf59da08, /tmp/futbol0152-offside.patch. Physical fixture32/32, seven unchanged gates passed. All five matched reports /tmp/offside0151-reports/matched-{seed}.log and manual direction gates 5/5.
Calls 0 vs2; flags5 vs9 (all five shot-only); intended flags0 vs2; progressive65 vs58; open lane observations924 vs878; identical pass volume and accuracy461/347; shots114 vs100; goals28 vs21; loose34.03% vs34.67%; 366 real run frames (6.1 sec across five games).
Measured seed1435 rejection context14,267; runner too far behind line4,054; pass distance89; gap too near34; recovery12; other pending kick5; closed lane0. No improved offside rate. Reject.

## B: earlier staging with prior 2.15s context
Seed1435: actual calls0 vs2; 126 staging frames, 146 timed run frames; progressive9 vs17; shots23 vs15. Fixture32/32. /tmp/offside0152-staged-1435.log. Reject.

## C: finite 3–8 tick tactical view
Local 00d6ba6a22e93f3bbef03c89df6efebbea663a34, /tmp/futbol0152-offside-perception.patch. Physical fixture18/18 with two actual mirrored AI passes and real offside calls after observed line changes. Seed1435 complete, calls2 vs2, flags4 vs4, 4 aged progressive pass selections, 0 actual observed/current eligibility mismatches, progressive13 vs17, shots18 vs15. Direction gate pass. /tmp/offside0152-perception-only-1435.log. Reject.

## D: 7–15 tick contested moving through-route view only
Local cf1952dc3af2c969ec8417d612d526b5f5cad10c, /tmp/futbol0152-offside-contested.patch. Physical fixture26/26. Two matched actual reports /tmp/offside0152-D/{1435,1415}.log and direction gates2/2.
Both games exactly identical natural outcomes to baseline (calls2+0, flags4+3, intended2+0, progressive17+9, shots15+24, passes96/69+103/78, same score and possession). Zero aged contested route selections and zero actual eligibility mismatch. Reject.

## E: persistent possession-phase off-ball depth organization
Local 2476c1ab90c57eccde111cf437919db18561c1b1, /tmp/futbol0152-possession-depth.patch. Actual mirrored fixture34/34: backwards-facing retained passer, one coordinated onside forward and supporting midfielder; same commitment retained across physical teammate relay/carrier handover; actual legal through pass after contact, physical receiver travel13.108m each direction, one completed through each, no falsely called offside; known offside receiver rejected.
Two pilots /tmp/offside0152-E/{1435,1415}.log, runtime and direction gates2/2.
- Seed1435 baseline→E: calls2→0, flags4→4, intended2→0; progressive17→17, shots15→27, passes96/69→98/74, score2–0→1–5, loose37.52→38.44%; 36 plans, 0 near-line frames, 0 viable through routes, 0 organized attempts/completed.
- Seed1415 baseline→E: calls0→0, flags3→0, intended0→0; progressive9→16 plus one organized through, shots24→26, passes103/78→83/65, score3–3→1–7, loose35.92→35.90%; 53 plans, 9 legal acceleration frames, 0 near-line frames, 1 viable/attempted/completed organized route.
Aggregate 89 phase plans produced 1 genuinely completed through route in 12 actual simulated minutes and 0 measured near-line (0–3m) frames. Progressive26→33+1, shot39→53, pass attempts199→181/147→139 complete, goals8→14 and strong red dominance. Actual offsides2→0. This proves real physical route capability but no robust match-flow quality improvement; score balance strongly regresses. Reject, stop experiment series.

## Conclusion
The current law correctly catches involvement at actual boot contact, including physical aerial/ground cases. Very few natural attacking receivers arrive near the defence's last legal line while a real pass is viable. Short runner correction, earlier staging, bounded human tactical perception, and persistent possession-phase plan have not yielded accepted natural match quality. Preserve baseline gameplay and all rules rather than increase event counters or knowingly select offside targets.
