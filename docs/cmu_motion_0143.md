# CMU captured-motion integration (0.14.3 candidate)

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

The original [CMU Graphics Lab Motion Capture Database](https://mocap.cs.cmu.edu/) permits project use, including commercial products; motion data itself must not be resold, including converted data. The source is the public [EntVista cleaned CMU subset](https://huggingface.co/datasets/EntVista/metrixel-cmu-mocap-clean), pinned to revision `6fb1a0e673f023f44684fd53aeb695e492aa36d5`. The mirror's license and attribution travel with the files. No raw BVH collection is redistributed in this game: compact retargeted samples used by the game's existing rig are embedded. Exact source hashes, source windows and generated script hash are in `assets/cmu_motion_source.json`.

Reproduce the conversion from the five listed source files with:
```sh
python3 tools/retarget_cmu_0143.py /path/to/licensed/bvh scripts/cmu_motion_data.gd assets/cmu_motion_source.json
```
The conversion uses hierarchical BVH forward kinematics and directional joint retargeting; NumPy and SciPy are build-time dependencies only. The phone does not need them or connectivity.

- Three captured soccer kicks (CMU subject 10 trials 01/02/03). A captured forward-swing phase proxy is used to retime the motion; the source BVH does **not** contain ball-contact sensor data. The real game contact remains the existing single timed physics impulse and boot IK. The short pass is an adapted kick, not a distinct captured pass.
- Left-foot use mirrors the right-foot capture. Specialized finesse, trivela, chip, aerial shot and cross retain their existing procedural animation until matching assets are sourced.
- Captured walk/run upper-body loops are phase-matched to the existing velocity/stride solver. Lower-body foot planting, controlled athlete movement, ball ownership and contact timings remain authoritative. No root translation is imported.
- Cosindra's first-touch, dribble and goalkeeper library clips need an account sign-in; they are **not** included yet. Rokoko promotional pack access requires registration; no unapproved subscription or mailing consent is used. CMU walk/run is the currently available captured alternative.
- No claims about physical phone FPS or visual quality before device verification. Existing animation and gameplay gates are unchanged.

Local validation after merging the 0.14.2 progression correction: 79/79 existing/integrated test invocations (including the previously failed seed and one unseeded flow) plus 16/16 dedicated CMU checks. Actual physical interception matrix: 240/240. All test thresholds preserved. Vulkan replay and CMU render checks are release-gated in GitHub Actions; local headless tests do not establish device FPS.
