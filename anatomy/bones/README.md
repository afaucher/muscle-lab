# Bones

Two whole-animal sets cut out of CT scans, with every bone in place, and loose ape bones from surface scans.

## Turtle and alligator, bones in place
Both CC0. Metres; x forward, y left, z up. Every mesh is closed. Each folder's `bones.json` lists each bone's middle, length, volume and distance from the scan.

| Set | What is there | Missing | Faces, size |
|---|---|---|---|
| [Snapping turtle](pictures/snapping_turtle.jpg) `snapping_turtle/` | Whole animal in 154 pieces: skull, jaw, throat bones, 8 neck vertebrae, shell, 7 belly plates, shoulder blades and coracoids, pelvis, 2 hip and 17 tail vertebrae, all limb bones to the claws | Kneecaps not seen; last bone of the left fifth finger | 105,700, 2.0 MB |
| [Alligator](pictures/alligator.jpg) `alligator/`, called Stumpy | Front half in 131 pieces: skull with teeth, jaw, 9 neck and 13 back vertebrae, ribs in their three natural sections, shoulders, whole left forelimb, belly ribs, back plates | **Hips, hind legs, tail**; right arm is a stump (`humerus_R_part`) | 157,800, 3.0 MB |

- **Closeness:** 95% of each surface is within 0.2 mm (turtle) or 0.15 mm (alligator) of the surface taken from the scan. That is the thinning only. The scans have 0.6 mm slices, so finger and toe bones and thin edges are no finer than that.
- **Outer surface only:** marrow space and small vessel holes are filled.
- **Names were given by eye.** Finger and toe counts, neck counts and left against right were checked. Small wrist and ankle bones are only numbered. Hand and foot names are `hand_<digit>_<bone>`: bone 0 is in the palm or sole, then outward. The wide first bone of the turtle's fifth toe counts as bone 0.
- **Joined pieces:** the turtle's `shell` includes its ribs and back vertebrae, and its `pelvis` is one piece. `hand_1_0_L` includes a wrist bone. The alligator's `neck_rib_2_and_3_R` is two ribs; `belly_ribs` and `back_plates` are many small bones in one file each.
- **Thin spots:** a few small holes in the shell are where the bone is very thin or light in the scan, not all real openings.
- **Cartilage is not there**, so bones stand slightly apart at the joints. The alligator's breastbone is cartilage and is missing.
- **Joint centres are not measured yet.** The pose is how the animal lay in the scanner: the turtle's neck is folded.

Rebuild: `python anatomy/tools/from_ct.py snapping_turtle "prior-art/anatomy/chelydra_ct/normal.zip" <work folder>`, or `alligator` with `prior-art/anatomy/alligator_ct/Alligator_CT_Datasets.zip`.

# Ape bones

85 single bones from the Smithsonian's public-domain (CC0) scans, thinned to about the density of the human meshes. **They are loose bones, not skeletons: nothing is placed at a joint, and no ape here has a spine, ribs, pelvis or shoulder blade.** The source has none for any ape.

| Set | Bones | Main animal | Age | Filled from other animals |
|---|---|---|---|---|
| [Chimpanzee](pictures/chimpanzee.jpg) | 20, left | USNM 395820, male | not recorded; growth lines look closed | cranium: 220327, male; its jaw is about 4% bigger |
| [Mountain gorilla](pictures/mountain_gorilla.jpg) | 33, right | USNM 395636, male | not recorded; growth lines look closed | cranium: 545028, male, jaw about 6% smaller, **braincase broken in the specimen**. Humerus, tibia, fibula, middle cuneiform: 397351, male, limb bones about 3% longer. Trapezoid: 396934, male |
| [Western gorilla](pictures/western_gorilla.jpg) | 26, left | USNM 176225, male | adult on the record | none |
| [Bonobo](pictures/bonobo.jpg) | 6, right | USNM 398227, female | **young: growth lines open, femur 164 mm** | none. The only bonobo offered |

Fillers keep their own size. Mirrored from the other side: mountain gorilla pisiform and triquetrum, western gorilla navicular and fourth metatarsal. For the opposite limb, mirror any paired bone.

## Missing
- **All four:** spine, sacrum, ribs, breastbone, pelvis, shoulder blade, collarbone, kneecap, and every finger and toe bone.
- **Chimpanzee:** also the whole hand (wrist and metacarpals).
- **Western gorilla:** also all six long limb bones and the fifth metacarpal.
- **Bonobo:** also cranium, fibula, hand and foot.

## How close to the scans
All 85 are in [`TABLE.md`](TABLE.md), with links and checksums in `bones.json`.

- **Limb, hand and foot bones:** 95% of each surface is within 0.35 mm of the scan. The worst single point is 1.2 mm in the adults and 1.8 mm in the bonobo.
- **Skulls and jaws:** 95% within 0.57 mm; worst point 3.5 mm, on the mountain gorilla's cranium.
- Joint surfaces and the larger ridges survive. Fine roughness where muscles attach, under about half a millimetre, does not.
- The scans also hold the marrow space and spongy bone inside. That was removed, and small vessel holes were closed. Distances are measured against the outer surface only.
- Seven gorilla scans had already been thinned by the Smithsonian (`_dec` in the file name).

## Using them
Metres, PLY, each in its scan's own axes and position. File names end in `_l` or `_r`. Draw both sides of the faces: 46 bones are fully closed, the rest have small gaps or a few faces turned inward.

Rebuild: `python anatomy/tools/from_scans.py prior-art/anatomy/smithsonian_apes`, then `bone_table.py` on the same folder. Needs numpy, scipy, fast_simplification and Blender.
