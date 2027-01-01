# EDO 1.1.0 — open-play attack and receiving

Base: verified main ab82bbf0f4ef097847ac5e84e4cc581d2ff8227a.

- Open play: bounded support assignment at 10 Hz, near post, penalty spot and far post (only when a third suitable runner is available). Own defenders retain depth; controlled players and existing wall-run reservations are excluded. Targets obey the current offside line; possession/restart clears stale routes.
- Cutbacks: a wide AI carrier near the byline can choose a deeper actual teammate rather than attempting an automatic cross or tight-angle shot. Rolling pass trajectory, receiver eligibility, lane interception risk and the live timed boot contact remain authoritative. If the receiver is marked, the option is rejected.
- Receiving: preparation is now weighted by closing time and relative motion. An ascending, receding, or laterally missing ball no longer triggers a premature trap. The animation remains visual only; ball physics and manual control are unchanged.
- Fixture runs for both goal directions, with actual rolling passes and ordinary boot reception; 29 assertions each at 60 and 120 render sampling. Existing 1.0.0 regressions and full match, Vulkan and signed export requirements remain mandatory. No synthetic events or quota-based whistles; no claimed POCO X6 Pro hardware FPS measurement.
- Version code 80, existing application ID and signing identity, existing career schema unchanged.

## Full-match follow-up

The first CI attempt passed four of five full matches. Seed 305 completed with zero invalid directions but no accepted manual through pass: the scripted test athlete had only 59 possession frames. The ordinary balanced match also deferred an explicit safe pass request behind tactical eligibility. Safe ground requests now use the same timed-contact route in balanced matches as in career, request expiry on opponent regain is explicit, and the test athlete uses camera-projected movement, a realistic supporting position and actual "İSTE" input. The original gates remain: complete match, zero invalid directions, at least one accepted manual normal and through pass, unchanged angular limits. The additional balanced request fixture validates actual reception, marked rejection and stale-request clearing (25/25). This is not a synthetic grant of possession.
