# Other people's work in this repository

| What | Where | Licence and credit |
|---|---|---|
| Muscle, tendon and bone shapes | `atlas/`, `godot/data/muscle_*`, `godot/data/bone_*`, `shader/` output | **Z-Anatomy**, CC BY-SA 4.0. Thinned, mirrored, given fibre directions and fitted to a moving body here. Anything built from these files must carry the same licence. The authors ask commercial users to contact them. |
| Detailed skeleton | `site/bones-*`, `site/break-*`, `bonefit.pkl` | **BodyParts3D** (Database Center for Life Science) by way of human-atlas, CC BY 4.0. Fitted to the simulated bones here. |
| The simulated body | `godot/data/demon.mjb` | **MyoSim** (`myofullbody`), Apache 2.0. Strengths and resting lengths adjusted by `strengths.py`; pelvis freed; meshes removed. |
| Physics engine | `godot/bin/mujoco.dll` | **MuJoCo** 4.2.0, Apache 2.0, unmodified. Notices in `godot/bin/licences/`. |
| Godot bindings | inside `godot/bin/demon.windows.dll` | **godot-cpp**, MIT. |
| Linear algebra | inside `godot/bin/demon.windows.dll` | **Eigen**, MPL 2.0, unmodified: https://eigen.tuxfamily.org |
| Behaviour tree | `godot/addons/beehave/` | **Beehave** 2.9.3 by bitbrain and contributors, MIT (licence in that folder). Two lines changed so it stays quiet when no debugger is attached: https://github.com/bitbrain/beehave |

Published muscle strengths compared in `strengths.csv` come from Saul et al. 2015, Rajagopal et al. 2016, Ward et al. 2009 and Murray et al. 2000.

## Demon voices
`godot/voices/`: moans, rasps and hisses recorded by a friend of the author and used with permission.

## Recorded stride for running

`godot/data/run_ref.txt` is one stride of clip 02_03 from the CMU Graphics Lab Motion Capture Database, made even on both sides and fitted to this skeleton. CMU places no restrictions on its use, commercial use included. BVH conversion by Bruce Hahne (cgspeed.com).

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
