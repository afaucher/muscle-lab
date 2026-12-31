# Other people's work in this repository

| What | Where | Licence and credit |
|---|---|---|
| Muscle, tendon and bone shapes | `atlas/`, `godot/data/muscle_*`, `godot/data/bone_*`, `shader/` output | **Z-Anatomy**, CC BY-SA 4.0. Thinned, mirrored, given fibre directions and fitted to a moving body here. Anything built from these files must carry the same licence. The authors ask commercial users to contact them. |
| Detailed skeleton | `site/bones-*`, `site/break-*`, `bonefit.pkl` | **BodyParts3D** (Database Center for Life Science) by way of human-atlas, CC BY 4.0. Fitted to the simulated bones here. |
| The simulated body | `godot/data/demon.mjb` | **MyoSim** (`myofullbody`), Apache 2.0. Strengths and resting lengths adjusted by `strengths.py`; pelvis freed; meshes removed. |
| Human in the anatomy library | `anatomy/species/human/` | Numbers from **MyoSim**, Apache 2.0, rewritten in our own format. `meshes/` and the `muscle_shapes` list from **Z-Anatomy**, CC BY-SA 4.0, thinned; anything built from them must carry the same licence. |
| Horse body in the anatomy library | `anatomy/species/horse_model/` | Rearranged from the supplementary tables of **van Bijlert, Geijtenbeek, Smit, Schulp and Bates 2024**, CC BY 4.0, https://doi.org/10.1093/icb/icae095. Axes changed, one inertia value lowered; both noted in the file. |
| Ostrich in the anatomy library | `anatomy/species/ostrich/` | Body, bones and muscle paths from **OstrichRL**, MIT, copyright 2021 Vittorio La Barbera and Fabio Pardo, https://github.com/vittorione94/ostrichrl (notice in that folder). Bones thinned, axes and names changed, some values lowered or replaced; noted in the file. Leg muscle strength, fibres and tendons from the **Rankin, Rubenson and Hutchinson 2016** simulations, CC0, https://doi.org/10.5061/dryad.fh3h6. Muscle weights and cross-sections from **Bishop, Wright and Pierce 2021**, CC BY 4.0, https://doi.org/10.7717/peerj.12574. |
| Ape bones in the anatomy library | `anatomy/bones/` | Scans by the **Smithsonian National Museum of Natural History**, Division of Mammals, CC0, https://3d.si.edu. Thinned, inner surfaces removed, a few mirrored; specimen numbers and links in `anatomy/bones/bones.json`. |
| Snapping turtle bones in the anatomy library | `anatomy/bones/snapping_turtle/` | Cut out of a CT scan published by **Schachner and others**, CC0, https://doi.org/10.5061/dryad.160mp. |
| Alligator bones in the anatomy library | `anatomy/bones/alligator/` | Cut out of the CT scan "Alligator Stumpy" in the **archosaur respiratory system** data set, CC0, https://doi.org/10.5061/dryad.3xsj3txdh. |
| Physics engine | `godot/bin/mujoco.dll` | **MuJoCo** 4.2.0, Apache 2.0, unmodified. Notices in `godot/bin/licences/`. |
| Godot bindings | inside `godot/bin/demon.windows.dll` | **godot-cpp**, MIT. |
| Linear algebra | inside `godot/bin/demon.windows.dll` | **Eigen**, MPL 2.0, unmodified: https://eigen.tuxfamily.org |
| Behaviour tree | `godot/addons/beehave/` | **Beehave** 2.9.3 by bitbrain and contributors, MIT (licence in that folder). Two lines changed so it stays quiet when no debugger is attached: https://github.com/bitbrain/beehave |

Published muscle strengths compared in `strengths.csv` come from Saul et al. 2015, Rajagopal et al. 2016, Ward et al. 2009 and Murray et al. 2000.

The animals in `anatomy/species/` hold measurements cited from published papers, each number naming its paper; no text, table or picture is copied. The full list with licences is `anatomy/sources.json`.

## Demon voices
`godot/voices/`: moans, rasps and hisses recorded by a friend of the author and used with permission.

## Recorded stride for running

`godot/data/run_ref.txt` is one stride of clip 02_03 from the CMU Graphics Lab Motion Capture Database, made even on both sides and fitted to this skeleton. CMU places no restrictions on its use, commercial use included. BVH conversion by Bruce Hahne (cgspeed.com).

The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
