# EDO 2.4 — live attacking cooperation and defensive coverage

The change is confined to tactical decisions, not pass/kick/ball physics, possession, player stats, referee rules, save schema, event frequencies or user-controlled actors.

- A genuine moving passer's wall-pass runner now commits to a reachable return station for the actual flight. It does not repeatedly move forward with each decision refresh; only a newly blocked destination or retreating offside line triggers a replan. The normal timed pass, receive and return hooks must still succeed physically.
- An available same-flank winger can make a diagonal run into a legal forward corridor while a nearby interior teammate fills his vacated wide lane. Both destinations are separately evaluated against real moving opponents, travel, stamina, teammate role, separation and legal release line. No defender is pulled out of rest defence; both human players, current wall runners, pressure helpers, depth runners and box runners are excluded. A bounded 1.65-second commitment ends on turnover, new pressing support, unavailable player or receding legal line. Home formation slots and identities never change.
- A small preference applies only to already-safe, onside, physically reachable passes ahead of a genuinely moving assigned runner. Existing user request, risk, offside and arrival checks remain.
- A second defender screens an actual projected forward threat or the central goalward lane, with preference for an attainable, fresh defender already goal-side. It does not join the nearest rear pursuer. The original primary goal-side interception/cover plan takes precedence. Other markers retain distinct opponents with a small previous-assignment continuity preference, without preventing a more dangerous threat from taking priority.

Activation: the established tactical mode gate (career, selected test match or non-balanced team identity). Neutral reference match keeps original tactical gates and decision behavior. New pair search is at most 5Hz for an unassigned possession; defensive screen recalculation at most 10Hz and reuses valid assignment preference. No synthetic possession, score, event count or ball state is added; diagnostic assignment count is only a plan observation.

## Regression evidence

- New tests/tactical_rotation_240.gd: 21/21 real 11v11 assertions (opposite lateral player motion through team_step, paired separation and onside destinations, original homes/user/ball unchanged, stable assignment, safe lead preference and blocked/unreachable/backwards rejection, turnover/restart cleanup, goal-side defensive screen and physically moved cover).
- tests/team_identity_0142.gd: 27/27, original 26 preserved plus actual committed return station across physical outgoing pass flight. First real pass, receiver contact, timed relay return and final physical receive continue to complete wall pass.
- Existing team_ai_0140 11/11; rival_support_0180 21/21; goal_side_defense_0149 20/20; arc_press_keeper_0200 39/39; tactical_evolution_0190 21/21.
