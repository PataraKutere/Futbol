# Free-ball interception regression

The original random MATCH_FLOW seed 5955357395767669803 reproduced the exact failing CI state: 2967 controlled frames out of 5967 (49.72%), 5 shots, 17 completed passes. A diagnostic trace showed 1452 pass-flight frames, 552 rolling-ball frames, 430 airborne frames, 1 stopped frame and 565 restart frames. No artificial possession or statistics were added.

A free rolling ball without a designated receiver now selects a legal AI runner by predicted 0.75 s reach (actual current velocity, acceleration and stamina), with incumbent preference to avoid jitter. User manual priority, designated receiver, contact envelope, ball drag, boundary/restart rules and physical possession are unchanged. The seed is now permanently added to the original unmodified CI gate.

Exact same seed: 3413 controlled frames / 6048 (56.43%), 6 shots, 17 completed passes, score 1–1 rather than 0–2. Existing focused ground interception 14/14, reception 63/63, passing direction 135/135, AI challenge 33/33 and rival context 18/18 remain green.
All eight previously pinned MATCH_FLOW fixtures and the new failing seed pass 9/9 with the original thresholds.
