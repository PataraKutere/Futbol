# 0.18 controlled player's contact feel

- Reception used an older two-camera conversion in `update_carrier`; now the actual active camera's pitch basis is shared with movement and kicks. The existing physical contact gate and pass completion accounting remain unchanged.
- When a rival occupies the desired first-touch lane, the player's requested direction is retained, but run-out speed and directional correction are reduced. With no manual direction, the receiving foot cushions toward shelter continuously with measured pressure. No stronger pull, instant stop or additional reach.
- In walking/jogging congestion only, use a smaller dribble pocket with less guide force. Open-field sprinting remains unchanged. Dedicated skill contacts use a shorter touch in tight but playable corridors, preserving the manual direction and ordinary contested-contact logic.
- Legal side-on impacts can release the exposed ball when the controlled athlete is either participant. They require current-tick real capsule collision, valid approach, sufficient relative closing speed, strength and ball exposure. Rear fouls retain their existing priority. The ball receives one bounded physical impulse, then remains loose; neither player is teleported or awarded possession and no new foul/restart/last-touch event is invented.
- Career schema, ball drag, pass/shot frozen tuning, test thresholds and AI tactics are unchanged.

Actual Godot 4.8 rigid-body/contact tests:

- `player_contact_feel_018.gd`: 62/62. Four real camera modes; third (shoulder) camera first-touch projected speed 2.18 m/s open vs 1.36 m/s occupied lane. Tight guide physical response 0.976 vs 0.838 m/s; real tight skill contact 1.949 vs 1.101 m/s. Actual opposing capsule impact for controlled athlete as attacker and defender, exposed/sheltered ball, no remote transfer, no duplicate release, no fake referee call.
- Existing `first_touch` 17/17, `receive_space_01242` 6/6, `dribble_skill_0153` 87/87, `practice_dribble_017` 66/66, `actual_rear_impact_0152` 16/16, `ai_challenge_0150` 33/33, `pass_direction_0141` 135/135, `receive_variation_0150` 63/63.

Physical Android device gameplay/FPS not measured by these tests.
