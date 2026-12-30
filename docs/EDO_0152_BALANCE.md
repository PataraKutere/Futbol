# EDO 0.15.2 — real collision rule correction and measured event audit
Five matched 6-minute directed-player simulations, same seeds 1415/1425/1435/1445/1455:
| Measure | 0.15.1 | accepted 0.15.2 collision source |
|---|---:|---:|
| Shots | 100 | 96 |
| Goals | 21 | 18 |
| Throws | 25 | 18 |
| Corners | 7 | 5 |
| Goal kicks | 2 | 0 |
| Fouls | 10 | 14 |
| Offsides | 2 | 2 |
| Yellow cards | 7 | 10 |
| Red cards | 1 | 0 |
| All passing | 347/461 (75.27%) | 338/439 (76.99%) |
| User passing | 36/44 (81.82%) | 37/43 (86.05%) |
| Loose-ball time | 34.67% | 34.02% |
The verified fix is an actual collision geometry correctness change: accurately use incoming physical velocity before CharacterBody collision response and true contact-normal closing, same existing rear/ball-distance/speed thresholds. Six real missed physical impacts now identified, not artificially incremented. Normal legal shoulder and ball-first situations remain non-fouls; one contact does not produce a duplicate whistle. 16/16 new physical fixtures, 5/5 full event reports with existing direction gate, 5/5 fixed MATCH_FLOW and 10 existing focused regression suites; root additionally validated combined creator/goal side/challenge/discipline/rear impact, 202 and 808 unchanged.
The requested natural game event **frequency target has not been achieved**. Boundary and offside candidates were tested and rejected: keeper lateral parry, aerial torso block, diversified repeated corner, touchline screen, guide control and glancing contacts; legal staged forward run and bounded perception alternatives. Some isolated physical fixtures succeeded but natural stats worsened or original gates failed. In particular a repeated-corner candidate's 23 corners were not treated as success; a real corner cycle is not the desired football experience. The accepted foul correction changes match trajectory and fewer throws/corners were observed in this small matched set. No fake counters, weakened thresholds, new prompts or score injection; no claim of full-stat completion. Report exact headless counts separately from physical phone play.
