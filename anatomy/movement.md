# How bodies move: what the papers say

Findings gathered by the Body Design session, 31 December 2026 and 1 January 2027, retold here. Names in brackets are entries in [`movement_sources.json`](movement_sources.json).

**How far to trust this.** Numbers marked † came from an automatic page summary, not from the page itself: check them before building on them. The studies of older people and robots are not healthy young humans; each line says who was tested.

## Falling sideways
- Older adults shoved sideways start with one of four steps: out with the leg on the loaded side, across in front, across behind, or a small step inwards with the free leg. The step out needs fewest steps to recover, 1.36 on average against 1.96 for the small step in.† A crossing leg swings about 1.7 times as long.† (`borrelli2019`)
- Their commonest recovery, 46%, was a free-leg step and then a step out with the loaded leg.† (`borrelli2021`)
- A robot that may not cross its legs gains almost nothing from extra steps when pushed towards the standing leg. The Nadia robot steps normally if that is enough and otherwise aims at a zone in front of or behind the standing leg. (`griffin2023`)

## Falling backwards
- Where the foot lands behind the pelvis decides success more than trunk lean: one degree of leg angle is worth about 10.7 of trunk angle. Steps that worked were 0.35 to 0.62 m long and took 0.28 to 0.30 s.† Tested on 24 people after a stroke and 21 healthy ones; which group a person was in did not improve the prediction. (`dekam2018`)
- Six young adults at the limit of one step moved the foot 0.72 m in 0.19 s, 0.21 s after the release. Largest lean they could recover from: 30.9 degrees forwards, 16.4 backwards, 21 to 23 sideways. ([conference abstract, title not recorded](https://media.isbweb.org/images/conf/2005/abstracts/0430.pdf))

## When to step, and how much else helps
- A simulated robot pushed sideways stood 20 N·s with fixed step timing and 117 N·s when timing could change. The two tests were not quite alike. (`khadiv2020`)
- A step 10% slower has to be 17% longer. In a model with human-like sizes, bending at the hip supplies about 10% of the ability to recover and the length of the foot about 25%; a quick step matters most. ([Koolen's thesis](https://repository.tudelft.nl/file/File_4dbf5f98-7569-44a7-ac93-14c79766b89e?preview=1))
- Letting the upper body turn shortened predicted forward steps by 8 to 17%.† (`aftab2016`)
- A second step adds 19% on average, a third 5%. (`zhang2016`)
- Keeping a planner and learning only the timing and landing zone beat the planner alone in every direction, in simulation. (`egle2024`)
- On broken ground, looking four steps ahead succeeded 83% of the time, two steps 74%. (`xiang2026`)

## Running: where the push points
- Seen from the side, the ground's push on a runner aims at a point **below** the body's centre of mass: about 30 cm below at 5 m/s (`drama2020`), about 19 cm in another study† (`firouzi2022`). Seen from the front it aims **above** it, by about 35 cm.†
- A point below the centre tips the trunk forwards while the foot is down. The measured swing of the trunk is small, 1.8 degrees.† (`drama2020`)
- In simulation a low point survives a drop in the ground and returns to normal running, in about 15 steps.† It spares the leg and costs the hip more. (`drama2020`)
- The point is not stable by itself: it has to be moved a little every step, from the error in trunk lean. (`drama2020`, `firouzi2022`)
- Not found: how to shift the point on purpose to speed up, brake or lean.

## Getting up
- Learned from nothing, with no recorded motion. Help with an upward pull mattered: without it, success from flat ground fell from 99.5% to 0. One judge for all goals at once also scored 0; separate judges were needed. The pull starts at 200 N and shrinks by 20 N with each success.† (`huang2025`)
- Two stages, first finding any way up and then making it smooth, gave 92 to 95% success. The first stage alone gave 25 to 43%. (`he2025`)
- Both are robots driven by motors, not muscles.

## Moving one body's motion to another
- Human motion was carried to a small two-legged robot and a four-legged one by hand-picking a few matching body parts, then learning; about 6 hours on one graphics card. The four-legged result was only judged by eye.† (`muller2026`)
- One controller learned 16 robots with two, four and six legs. On a new body, a short extra training from it was the only way in that test to reach a good gait. (`bohlinger2025`)

## Simulators and planning
- MuJoCo Warp, a graphics-card version of our simulator, is built for many copies at once, not for one fast one. Its pages do not say whether muscles are supported. (`mujoco_warp_source_code`, `mujoco_warp_documentation`)
- Planning by trying many short futures: a robot dog needs 30 tries and 20 to 30 ms; a humanoid needs 60 to 70, too slow for real time. (`schramm2026`)

## Left out
- Advice on our own character and worked-out targets: those stay with the Body Design session.
- MuscleMimic: links only.
- Of 177 links, 41 were news, patents, encyclopedias, product pages or repeats, and 4 were papers the library already had.
