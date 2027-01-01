# Joint families

The idea to test: a few kinds of joint, each with a handful of numbers, cover every species; a species' joint is one setting of those numbers. So far twelve kinds cover the human, the horse and one crab leg without a leftover. That is three animals, and the kangaroo and turtle entries below are from papers' summaries, so treat it as promising, not proven.

`family` in a species file uses the names below. Ranges in the tables are degrees.

| Family | What moves | Numbers that set it |
|---|---|---|
| `fused` | Nothing | none |
| `hinge` | One swing | axis, centre, two end angles |
| `pivot` | One twist along the bone | axis, two end angles |
| `saddle` | Two swings, no twist of its own | two axes (they need not cross), four end angles |
| `ball` | Three turns about one centre | centre, a cone of swing (its direction and width), twist range |
| `rolling_hinge` | One swing whose centre travels | swing range, plus two curves: twist against swing, slide against swing |
| `sesamoid` | A bone riding in a tendon | the curve it follows; how far it holds the tendon off the joint (the lever arm it buys) |
| `spinal` | A stack of small joints | number of steps, bend/side/twist per step, how the total is shared along the stack, stiffness |
| `sling` | A bone held on by muscle alone | the surface it slides on, slide and turn ranges, which muscles hang it; strut or none |
| `shell_pivot` | A limb girdle turning inside a shell | axis, two contact points, range |
| `free` | A whole body in the world | none |
| `helper` | A modelling part | not anatomy |

Any joint may also be **coupled**: one motion drags another through a cord, a ligament or a bone's shape. That is an extra curve between two motions, not a family (`couplings`).

## Where each species sits

### hinge
| Joint | Range | Source |
|---|---|---|
| Horse elbow, walking | 109 to 154 between the bones | nicodemus2006 |
| Horse carpus, walking | 131 to 185 | nicodemus2006 |
| Horse front fetlock, walking | 177 to 222 | nicodemus2006 |
| Horse hock, walking | 127 to 167 | nicodemus2006 |
| Horse hind fetlock, walking | 156 to 216 | nicodemus2006 |
| Crab last leg, body outwards | 91, 120, 25, 117, 77, 113 in total | schmidt2020 |
| Shore crab, mean of all walking legs, body outwards | 123, 138, 26, 123, 79, 151 in total | vidalgadea2008 |
| Spider crab (walks forwards), the same | 128, 130, 30, 144, 97, 147 in total | vidalgadea2008 |
| Human elbow, finger, ankle, toe | see `species/human` | myosim |

The horse numbers are what a walk uses, not where the joint stops. The crab numbers are the opposite: how far the bare shell parts can go.

**Two crab papers, two methods, much the same leg.** The middle four joints agree within 18 degrees (120 and 138, 25 and 26, 117 and 123, 77 and 79). The first and last differ more: 91 against 123, and 113 against 151. One is the last leg of one Mediterranean shore crab, the other a mean over every walking leg of a close relative. At rest the shore crab's first joint holds each leg nearly square to the body (159 to 175 degrees); the forward-walking spider crab fans its legs out.

**A crab joint is the purest hinge there is.** Two pegs, one on each side of the tube, and no other freedom. One hinge alone is a poor leg, so the crab puts six in a row with each axis turned nearly at right angles to the last (79 to 89 degrees over most of the leg). Two neighbours crossed like that act as a saddle, three as a ball. A crab "hip" is therefore a ball built from hinges a few millimetres apart.

### ball
| Joint | Note |
|---|---|
| Human shoulder, hip | Wide cones |
| Horse hip | A ball, but the thigh lies against the flank and mostly swings fore and aft: 88 to 111 walking |
| Horse shoulder | A ball in shape, held to nearly one plane by the muscles around it |

Same family, very different cone. The horse's shoulder shows that the cone can be set by muscle and not by bone.

### rolling_hinge
Human knee and horse stifle. In the horse: 13 degrees of twist and 6 of sideways tilt come with the bend, and the contact point travels 13 to 16 mm (he2023).

### sesamoid
Human and horse kneecap. The horse can hook its kneecap over a ridge of the thigh bone and stand without effort: a `sesamoid` with a lock, one more number (the angle where it catches).

### spinal
| Stretch | Steps | Range |
|---|---|---|
| Human lower back | 5 | about 22 bend, 18 side, 12 twist per step (L2 to L3) |
| Horse skull on neck | 1 | 86 bend, 27 twist |
| Horse C1 on C2 | 1 | 107.5 twist, almost nothing else |
| Horse C2 to T1 | 6 | 25 to 45 side, under 3 twist per step |
| Horse back | about 24 (general knowledge) | Stiff. Most bending at the loin-sacrum joint; degrees not read |
| Kangaroo tail | about 20 (general knowledge) | Not found in an open source |

A neck, a back and a tail differ in how the range is shared along the stack. Horse neck: twist in one step, side bend in the rest. The human's neck in our body is rigid, so **there is no human neck to compare with**.

### sling
| | Strut to the breastbone | What hangs the trunk |
|---|---|---|
| Human | Collarbone: the blade travels on an arc | Trapezius, serratus and others, arms hanging |
| Horse | None | Serratus ventralis carries the chest between the blades; the blade turns about 15 at the trot, 30 at the gallop (watson2007) |

One switch, strut or no strut, and which way the load runs: a human arm hangs from the trunk, a horse's trunk hangs from the arms.

### shell_pivot
| | Shoulder girdle | Hip girdle |
|---|---|---|
| River turtle, walking | about 39 | about 18 |
| Same, swimming | about 36 | about 9 |
| Side-necked turtles | not looked up | fused to the shell |

(mayerl2019, abstract.) The girdle is held at top and bottom by muscle and springy cartilage and turns like a door between them.

### saddle, pivot, fused
Saddle: human wrist, thumb base, knuckles, collarbone. Pivot: human forearm twist; the horse has lost it, its two forearm bones are one. Fused: sacrum in both; ribs to shell in the turtle.

## Couplings worth copying
- **Horse stifle and hock**: two cords, one in front, one behind, so the hock follows the stifle and one muscle group folds or straightens the whole leg.
- **Human shoulder blade and arm**: the blade supplies part of every arm lift.
- **Human back**: one bend shared over five joints by fixed curves.

## What this says about the two example creatures

**Five-legged centaur.** Three joins decide whether it works.
1. *Human trunk on a horse's chest.* The seat of the horse's neck is a `spinal` stack that lets go of 25 to 45 degrees of side bend per step. A human trunk there weighs far more than a neck and head, so it needs the human lower back's numbers, not the horse neck's.
2. *Front legs* keep the horse's `sling`. The human arms bring their own, with collarbones, on the upper trunk: two different slings on one animal, which no real animal has.
3. *Fifth leg.* If it copies the kangaroo's tail it is a `spinal` stack that pushes, fixed at the sacrum, with muscle on all sides. There is one known precedent for a tail doing a leg's work (oconnor2014). If it is a horse-like leg on the midline, it needs a girdle that no real animal provides.

**Crab shell with human limbs and two heads for eyes.**
1. *Legs on a shell wall.* A human hip ball needs a deep socket and muscle around it. A shell gives a rim with muscle only inside. Two ways out: the crab's (crossed hinges, muscle inside the tube) or the turtle's (a girdle inside the shell with a normal ball on it, `shell_pivot`). Keeping human legs and arms means the turtle's way.
2. *Big hands*: a scaling question. Cross-section grows with the square of size and weight with the cube, so the forearm must grow more than in proportion.
3. *Heads as eyes*: a `spinal` stack each, with range spread evenly; the crab's own eye stalks were not looked up.

## Still open
- True limits for every horse limb joint. The one list of passive limits found (goniometry2016) is behind a paywall.
- Kangaroo tail: dawson2014.
- Leg-by-leg crab ranges: vidalgadea2008 prints the means as numbers (above) but each leg only as a graph.
- Whether `sling` needs the full surface it slides on, or whether a turn and a slide are enough, as the horse model assumes.
