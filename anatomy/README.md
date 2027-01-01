# Anatomy library

Skeletons, joints and muscles of many species, in one format, every number with its source. The human simulated in this repository is species number one and sets the standard.

| | |
|---|---|
| [`FORMAT.md`](FORMAT.md) | How a species file is written |
| [`joints.md`](joints.md) | The joint families and where each species sits |
| [`sources.json`](sources.json) | Every source: link, licence, what it holds, whether it was read |
| [`movement.md`](movement.md) | What papers say about balance, stepping, running, getting up and moving one body's motion to another; their list is [`movement_sources.json`](movement_sources.json) |
| [`downloads.md`](downloads.md) | Files worth fetching, waiting for approval |
| `species/` | human; horse (single muscles, as dissected); horse_model (a whole horse that moves, muscles in groups); [ostrich](species/ostrich/pictures/standing.jpg) (whole bird with bones; muscles of legs and neck); shore crab (last leg only) |

Check everything: `python anatomy/tools/check.py`

## The yardstick

"Human quality" means a number for each of these, and it is measured, not judged: the checker prints the share filled.

- **Per segment**: bone surface; mass; mass centre; inertia about three axes.
- **Per joint**: centre; axis; true range.
- **Per muscle**: attachments; path, with the surfaces it wraps over; cross-section (PCSA); fibre length; pennation (the angle of the fibres to the pull); lever arm.

### What is entered now

| Yardstick | Human | Horse | Horse model | Ostrich | Crab, last leg |
|---|---|---|---|---|---|
| Bone surface | 100% | 0 | 0 | 100% | 0 |
| Segment mass | 100% | 100% | 100% | 100% | 0 |
| Mass centre | 100% | 73% | 100% | 100% | 0 |
| Inertia | 100% | 24% (one axis of three) | 100% | 100% | 0 |
| Joint centre | 100% | 0 | 100% | 100% | 0 |
| Joint axis | 100% | 68% | 100%, side view | 100% | 0 |
| Joint range | 100% | 0 (walking ranges only) | 0 | 100% (wings held still) | 100% (size only) |
| Attachments | 100% | 69%, in words | 100% of 25 groups | 94% | no muscles |
| Muscle path | 100% | 0 | 100% | 94% | |
| Cross-section | 16% | 69% | 0 | 30% | |
| Fibre length | 65% | 69% | 100%, fitted | 54%, legs | |
| Pennation | 0 | 49% | 0 | 54%, legs | |
| Lever arm | 100% | 30% | 100% | 94% | |

Horse muscle shares count the 26 muscles known to be missing, ostrich shares the 7 groups known to be missing.

**The horse model holds together.** Built in MuJoCo it weighs 545 kg with its mass centre where the authors put it. Its lever arms, worked out here, land near the dissected ones: 34 mm against 31 to 33 for the front shin muscle at the hock, 79 against 86 to 92 for the calf, 69 against 39 to 52 for the big hip extensor. One published value, the shoulder blade's inertia, was 13% beyond what a solid body allows and was lowered; the file says so.

**The ostrich holds together, with weak spots.** Built from our file alone it weighs 78.6 kg and matches the authors' own model in 40 random poses (within a hundredth of a millimetre).
- *Muscle size agrees with dissection.* The leg strengths imply 15.0% of body weight as muscle in each leg; dissected birds had 13.5%. Muscle by muscle, 17 of 19 strengths are within 30% of what the dissected cross-sections give, scaled to this weight.
- *Lever arms are mixed* against tendon-travel measurements on six birds (`smith2007`, mid-stance). Good: hip flexor 127 mm against 133, calf at the ankle 40 against 49, toe flexors at the ankle 34 to 37 against 34. Poor: toe flexors at the toe base 12 to 25 against 50, outer knee extensor 47 against 15, back part of the big two-joint hip muscle 164 against 71, and fibularis longus pulls the ankle the wrong way. Both numbers are on each muscle.
- *Do not trust*: neck muscle strengths (one round number for all), the trunk's inertia, tendon lengths noted as not fitting (16 of 34 leg muscles), and calf, shin and toe lines when the ankle is bent beyond about 105 degrees.
- *Two birds in one body*: legs from one, neck, head and wings from another.
- *Changed by us*: the authors' simulation strengthened every leg muscle by 500 to 4500 N; the file keeps the lower, dissection-based strength and notes theirs. Their left and right wings were swapped.

**The human is not perfect, and the yardstick shows where.** It has no pennation at all, cross-sections for one muscle in six, no usable fibre length for 146 muscles, a neck that does not move and a ribcage in one block. It is complete as a *moving body*; the horse papers are better on *what is inside a muscle*. An ideal species needs both.

The human file is a full copy: a body built from it alone matches the original in 40 random poses (position within 1e-9 m, joint torque within 7e-6 Nm).

## What open sources offer, by species

Graded on what could be entered. Opened by now: horse tables, ostrich, chimpanzee (whole body), gorilla, tinamou, greyhound, crocodile, turtle, and the 45-species table. **The dog row is still from its web page**: the files need a SimTK account. See [`downloads.md`](downloads.md).

●●● most of the body · ●● one limb or most of a limb · ● a few values · – nothing open found

| | Bones | Mass, inertia | Joint centres, axes | True joint range | Muscle paths | Cross-section, fibre | Pennation | Lever arms | Main gaps |
|---|---|---|---|---|---|---|---|---|---|
| **Human** | ●●● | ●●● | ●●● | ●●● | ●●● | ●● | – | ●●● | Neck, pennation |
| **Ostrich** | ●●● | ●●● | ●●● | ●● | ●●● legs and neck | ●● | ●● | ●●● | Muscles of wing and trunk |
| **Dog** | ●●● | ●●● | ●●● | ●● | ●●● | ●●● | ●● | ●●● | Moving spine; head, belly, toe muscles |
| **Horse** | ●● [candidates](downloads.md) | ●●● | ●●● side view | ● | ●●● grouped, side view | ●●● | ●● | ●● | Shoulder and trunk muscles; joint limits; sideways motion |
| **Chimpanzee** | ●●● [single bones here](bones/README.md), whole body in hand | ●●● | ●●● | ● | ●●● | ●●● | ● | ●● | Real joint limits; hands |
| **Gorilla** | ● [single bones here](bones/README.md) | ●● | ●● | ● | ●● | ●●● | ● | ●● | No whole-body model |
| **Tinamou** (small ground bird) | ●● | ●● | ●● | ● | ●● | ●● | ●● | ●● | Wing, neck |
| **Cat** | – | – | ● | ● | – | ●●● | ●● | ● | Models exist but licence unknown or no changes allowed |
| **Crocodilian** | ●● [front half of an alligator, in place](bones/README.md) | ● | ●● | ●● | ● | ●●● | ●● | ● | Forelimb model, tail; model files not located |
| **Lizard** (monitor) | – | – | – | – | – | ●●● | ●● | – | Everything but muscle size |
| **Kangaroo** | – | ● | ● | – | – | – | – | ● | The tail: anatomy behind a paywall, no model. Quokka and kangaroo rat legs are stand-ins |
| **Turtle** | ●●● [whole snapping turtle, in place](bones/README.md) | – | ● | ● | – | ● | – | ● | Five hindlimb muscles and forearm muscle masses are all there is |
| **Elephant** | – | – | – | – | – | – | – | ● | Everything. Only leverage was published openly |
| **Crab** | – | – | ● axes | ●● | – | – | – | – | Everything but ranges and axes |

Muscle size for 45 species, from tiger and rhino to tinamou and alligator, sits in one open spreadsheet (`bishop2021amniotes`): the single most useful file for going wide.

### Who can reach human quality
- **Nearest now**: ostrich, entered. Wing, trunk and tail muscles and real neck strengths are what is missing.
- **Near it, files behind an account**: dog.
- **Near it with work of our own**: horse. The body now moves, but only in the side view and with grouped muscles; joining it to the single muscles in `species/horse`, and giving it sideways motion, is the work. About a sixth of its forelimb muscle has no open horse numbers.
- **Good legs, sketchy rest**: chimpanzee, gorilla, tinamou, crocodile.
- **Useful for a joint or an idea, not a body**: turtle, kangaroo, cat, monitor lizard.
- **Not from open data**: elephant and crab. A crab would need a scan and a dissection paper, or numbers marked as estimates.

## What may go in this repository

Three groups, marked `redistribute` in [`sources.json`](sources.json):
1. **Files may be published, with credit**: Shadowfax, dogmodel, chimpanzee hindlimb model, OstrichRL (MIT); everything marked CC BY or CC0.
2. **Facts only: cite the number, copy nothing.** Most anatomy papers, including all the horse muscle papers.
3. **Keep out of the repository, private reference at best**: anything non-commercial (sheep and rat legs, chimpanzee motion files, the SimTK copy of the ostrich simulations), no-changes (cat forelimb), licence not stated (cat hindlimb), and MorphoSource scans, whose standard terms send people back to the site and need an account. Nothing from MuscleMimic.

**One judgement to confirm.** The horse file holds most of the values printed in several papers' muscle tables, each cited, arranged by muscle in our own layout with our own words. Measurements are facts, but this is close to the line "no tables wholesale". For the hindlimb the worry is small: 32 of those rows are also published in the open 45-species table (CC BY 4.0). That table has no horse forelimb, so the forelimb numbers rest on the papers alone.

## Adding a species
1. Make `species/<name>/species.json` following [`FORMAT.md`](FORMAT.md). Put the source in `sources.json` first, licence included.
2. Enter values as measured, on the animal measured. Leave the rest out and say so in `gaps`.
3. Run the checker until it says ALL GOOD, and read its warnings.
4. If files were copied in, add them to the root `THIRD_PARTY.md`.
