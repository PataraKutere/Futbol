# Shot cancel target, round chase and aerial request UI

Holding the normal shot gesture shows a distinct red **İPTAL** target with a
dashed directional guide. It is positioned diagonally up/left, well outside
the short directional swipe range, in the same safe-area-aware coordinates as
the physical hitbox. The active shot finger must drag through or release
inside the visible circle. Cancellation latches immediately, zeros charge and
never shoots when returning to the original button. A sparse real drag event
can cross the circle along its observed segment; a release outside the target
does not invent an unseen swipe. Other touch IDs remain independent.

The existing normal, power, finesse, outside-foot and chip swipes keep their
meaning. Pass and cross hold/cancel thresholds are untouched. OS cancel,
turnover, restart and replay routing retain input quarantine.

TOPA KOŞ is now an original running-player-and-ball icon inside the same
round control skin and nominal radius as ŞUT, smaller than DEPAR. Its circle
is hit-tested, with actual rendered outer-ring separation from the action
circles, analog and radar. Existing teammate/opponent/loose-ball enable rules
and personal-possession disable rules are preserved. No movement or tackling
physics are changed by this UI package.

When a teammate owns the ball, ORTA now displays and immediately emits the
distinct **ORTA İSTE** request identifier; owner ORTA remains the real charged
cross. Its request handling is implemented separately in match gameplay.

The headless test covers 18 combinations of viewport and 85/100/115% control
scale, gesture styles, explicit cancellation boundaries, actual drag segments,
pointer ownership and contextual control. Its optional Vulkan proof captures
the real rendered target only while charging, with red-pixel verification.
