# The species file

One folder per species: `species/<name>/species.json`, with bone surfaces beside it in `meshes/` (PLY, metres, in the axes of their segment). The same file serves an inside skeleton and an outside one. `python anatomy/tools/check.py` checks every file; it needs only Python.

## Three rules

1. **Every number says where it came from.** Each bone, joint, muscle carries `src` (an id in `sources.json`) and `how`. If one field came from elsewhere, that field becomes `{"v": 0.12, "src": "...", "how": "...", "note": "..."}`; what it leaves out it takes from the object around it.
2. **A missing value is left out.** Never zero, never a guess. What is missing goes in words in `gaps`, and muscles known to exist but not entered go in `missing_muscles`.
3. **Field names carry their unit**: `_kg _m _cm2 _deg _N _kgm2`, `_frac` for a share.

| `how` | Meaning |
|---|---|
| `measured` | Measured on a real animal |
| `derived` | Worked out from measured or model values |
| `model` | Taken from someone's simulated body, where fitting may have moved it |
| `estimated` | A judgement. Needs a `note` |
| `scaled` | From another animal or another size. Needs a `note` |
| `unverified` | General knowledge, not yet checked against a page |

## Axes

`frame` names the body's directions; forward × left = up. **They differ by species: the human looks along −y with +z up, the horse and the crab along +x with +z up, the horse model along +x with +y up.** Read it, do not assume.
Each segment has its own axes. `pos_m` and `quat_wxyz` place it in its parent. Any other position is in the axes of the segment it names.
`mirrored: true` means only the right side is written and the left is its mirror image. The human has both sides written out.

## Sections

| Section | One entry is | Main fields |
|---|---|---|
| `segments` | A bone, or bones that move as one | `parent`, `pos_m`, `quat_wxyz`, `mass_kg`, `com_m` or `com_frac`, `inertia_kgm2` with `inertia_quat_wxyz`, or `inertia_transverse_kgm2` when only the side-view value is known, `length_m`, `meshes` |
| `joints` | The joint between `child` and `parent` | `family` (see `joints.md`), `dofs` |
| `joints[].dofs` | One way it can move | `type` hinge or slide, `axis`, `centre_m`, and one of `range_deg` (true limits), `range_total_deg` (only the size is known). Listed from the parent outwards |
| `joints[].observed` | A range seen in some activity. **Not a limit** | `dof`, `activity`, `joint_angle_deg` or `total_deg` |
| `joints[].levels` | One step of a spine | whatever was measured there |
| `couplings` | One motion that drags another | `dof` = Σ `poly[k]` · `follows`^k. Radians or metres. No `poly`: the link is real, its curve unknown |
| `muscles` | One muscle, or one line of pull | `path` (points and `wrap`s in order) or `origin` and `insertion` in words, `mass_kg`, `fibre_length_m`, `pennation_deg`, `pcsa_cm2`, `peak_force_N`, `tendon_*`, `lever_arms` |
| `ligaments` | The same, passive | |
| `wraps` | A round surface a muscle slides over | `segment`, `shape`, `radius_m`, `pos_m` |
| `muscle_shapes` | A muscle's visible body | `mass_kg`, `cables`: which `muscles` pull inside it |
| `specimens` | Which animals were measured, and how heavy | |
| `poses` | Named sets of joint values | |

`helper: true` marks a part that exists only to make a model work. `included_in` marks a part whose mass is already counted in another. `sim` holds simulation settings that are not anatomy. `specific_tension_N_cm2` is the force per cross-section to assume when a muscle has a cross-section but no force.

Values are stored as measured, on the animal measured. Bringing two animals to one size is the reader's job: length grows with mass^⅓, cross-section with mass^⅔, inertia with mass^(5/3).

## Tools

| | |
|---|---|
| `tools/check.py [name]` | Finds broken structure, numbers with no source, impossible values; prints how much of the yardstick is filled |
| `tools/from_human.py` | Rebuilds the human from the simulated body. Run it again if that body changes |
| `tools/from_horse_model.py <xlsx>` | Rebuilds `horse_model` from the authors' tables |
| `tools/from_ostrich.py <model folder> <osim> <xlsx> [keep]` | Rebuilds `ostrich` from the authors' files and compares it with their model. Needs Blender unless `keep` |
| `tools/rebuild.py [name]` | Builds a MuJoCo body from a file with full geometry (human, horse_model, ostrich); the human is also compared with the original |
| `tools/fmt.py` | `load(name)`, `val(field)`, `sources()` for any other script |
