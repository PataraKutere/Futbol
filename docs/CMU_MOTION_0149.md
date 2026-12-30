# Additional shared motion references
The application uses six additional real CMU human motion clips from the same
pinned, cleaned BVH source as the prior three soccer kicks and two gait cycles.
The exact source filenames, original capture frame ranges, FPS, SHA-256s, clip
metrics and generated-data digest are in `assets/cmu_motion_extra_source.json`.
Only the compact retargeted rotations are included, not the raw downloaded BVHs.

| Recorded action | Runtime use |
|---|---|
| 38_03 run around a circle | left-turn upper-body balance cycle, mirrored right |
| 77_10 careful run | upper-body balance while controlling the ball |
| 104_10 jogstop | deceleration/recovery selected by measured pace |
| 49_04 run-leap | arm swing during jumping headers |
| 13_10 jump up to grab / reach | post-contact upper-body recovery on high punches |
| 10_05 soccer kick ball | fourth normal-shot variation; arms/torso reference in crosses |

The general-purpose captures are honestly used as motion **references**,
not relabeled football dribbling, heading, goalkeeping or cross-specific
recordings. The captured kick phase is a foot-swing velocity proxy because
there is no ball track in the BVH. The existing physics, actual timed contact,
support foot IK, first-touch technique, header height and keeper reach/hold
remain authoritative. No root motion, gameplay tuning, save or match changes.
All players share the same data; no extra skeletons, meshes or draw calls.

## Reproduce
Use the licensed BVH files at the exact mirror revision and verified license
file described in the manifest; run
`python tools/retarget_cmu_0149.py SOURCE_DIR scripts/cmu_motion_extra_data.gd assets/cmu_motion_extra_source.json`.
The previous retargeter supplies the same coordinate conversion and rig mapping.
The original generated data and manifest are unchanged.

## Credits and terms
[CMU Graphics Lab Motion Capture Database](https://mocap.cs.cmu.edu/) permits
project use, including commercial products, but not direct resale of the
motion data, even converted. The [pinned cleaned derivative terms](https://huggingface.co/datasets/EntVista/metrixel-cmu-mocap-clean/resolve/6fb1a0e673f023f44684fd53aeb695e492aa36d5/LICENSE.md)
were re-downloaded and SHA-256 verified for this pack.

The data used in this project was obtained from mocap.cs.cmu.edu. The database
was created with funding from NSF EIA-0196217.
