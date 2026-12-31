# Wide-play decision and diagnostic follow-up
The full-match experiments use Godot 4.8 fixed 60 Hz physics, five identical
seeds 1415/1425/1435/1445/1455, scripted one-player input and six active minutes
per match. They do not represent a human session or phone FPS. All 15 games
in the three compared groups completed and passed their manual-direction gate.

The early emergency-clearance branch was evaluated with real pressure, a
blocked dribble lane, and the availability of a safety pass. Its five matches
were identical to the current-source baseline; the branch was not retained.

A separate actual defect was found: an accepted defensive clearance has no
named receiver, but the general delayed pass path assigned the nearest
teammate anyway, including to points outside the pitch. The new explicit
clearance intent permits ordinary loose-ball pursuit without creating an
intended receiver. This does **not** change the trajectory, kicking power,
contact radius, offside/referee rules, or any event counter.

| Per match | Baseline | No invented clearance recipient |
|---|---:|---:|
| Shots | 18.2 | 17.0 |
| Goals | 3.0 | 2.2 |
| Pass completion (including clearance attempts) | 79.21% | 77.28% |
| Throws | 3.2 | 3.2 |
| Corners | 0.8 | 1.4 |
| Offsides | 0.0 | 0.0 |
| Fouls | 2.6 | 2.0 |
| Yellow cards | 1.2 | 0.8 |
| Loose-ball frames | 33.97% | 33.87% |

This is a small sample, and the statistical targets are **not met**. The
candidate reduces a specific incorrect assignment; it is not a claim that
the match balance is finished. Fewer successful clearance-as-pass attempts,
lower shots and fewer fouls must be reported alongside higher corners.
The two teams, seeds, user-direction checks and original physics thresholds
are unchanged. Diagnostic episodes now close at real opposing control even
when the ball never leaves the wide zone, preventing a subsequent unrelated
possession from being attributed to the previous attack.
