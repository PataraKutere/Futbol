# 0.14.4 — special action presentation

Original authored procedural phases on the existing 14-bone skinned athlete.
No external animation pack, sign-in, new dependencies or network at runtime.
This is not additional recorded mocap; 0.14.3 CMU samples are unchanged.

* Four directional tricks: load and sell body feint, step-over, chop-cut and
  slow lateral sole-roll. Locomotion supplies the base; the action bridge
  owns cancellation. No added ball impulse or gameplay movement.
* Receive: actual aerial contact chooses the side; chest and thigh now have
  absorption/recovery phases. Ground contact keeps the existing IK and
  authoritative physical impulse.
* Keeper: bent-knee ready pose, forecast reach on the correct local side,
  parry follow-through/body absorption, and held-ball arms persist while the
  keeper owns a secured catch. Misses never add contact. Save timers and
  actual glove reach, physics and distribution are unchanged.
* Restarts clear visual root offsets. Career schema, pass and shot balance,
  fixed timestep and existing test thresholds are not changed.

The new test checks 43 skeletal/action invariants across both teams, contact,
distinct trick/receive phases, cancellation and no physical root motion.
Existing CMU, contact, first-touch, keeper, gameplay and replay tests remain.
