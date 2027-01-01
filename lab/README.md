# The Lab

A window for designing bodies: turn the joints, see what each pose costs, resize bones, shoot muscles out, string poses into a movement. Open it with `lab.cmd`.

| In the window | |
|---|---|
| Drag a dot | bends that limb (the lower back when there is no limb) |
| Click a dot or a muscle | shows it on the right: angles, range, load, size; or shoot it out and heal it |
| Right-drag, middle-drag, wheel | look around, shift, zoom. 1 to 5: front, quarter, side, back, top |
| Space, K, Delete | play, set a key, remove a key |
| Ctrl+Z, Ctrl+Y | undo, redo |

Colours of the dots: green is easy, red is more than the muscles can hold, grey means the body would fall over, so the loads mean little.
All loads are for **holding still**. A movement made of keys is judged the same way, moment by moment, without counting speed. The crab's own movements are the exception, see below.

## How it fits together

- `bodies/*.json`: the body. The window and Claude both edit it, and either sees the other's change within a moment. `mine` lists what was set by hand in the window: nobody else changes those. Sizes work down the limb: a bigger thigh brings a bigger shin.
- `brain.py`: the physics. The window starts it and talks to it over its input and output. It builds the body with `../creatures/splice.py`. What it prints goes to `out/brain.log`.
- `ask.py`: how Claude looks at the open window and changes the body. Run it without arguments for help.
- `../godot/scripts/lab/lab.tscn`, `../godot/scripts/lab/`: the window. Neither is in the packaged game.

## Bodies with a shell

`lab.cmd crab` opens the crab: a shell on eight human legs, arms for claws, two heads for eyes. `"plan": "shell"` in its file means that a shell, not a pelvis and ribs, is the centre of the skeleton. `build` holds its numbers: metres, degrees, and sizes against a human's. `../creatures/shell.py` builds it and says why it is built that way.

- Legs: `long`, then `thick` (thigh), `shin` and `foot`. They were chosen so that any four of the eight can hold it up.
- The muscles are human ones that take hold of walls inside the shell. The necks are three human necks long (`long`), start in the soft body inside and leave through sockets (`hole`); each bends at three places. Their muscles are drawn but do not pull yet: a spring holds them.

- Movements: **Walk left**, **Walk right**, **Slam** and **Claw**, and the strikes while it walks (**Left + slam** and so on), at the bottom of the window. These are not drawn by hand: `../creatures/crab.py` stands the crab in the physics and its muscles do the work, so the loads shown are the real ones, with speed and weight. The first time takes about 20 seconds, and again after its build, sizes or limits change (kept in `out/clips/`). If the changed body cannot do it, you see it fall. **Slow** plays at a quarter of the speed. Touch the pose to go back to it.
- `python ../creatures/crab.py 20 "seed=1" "P=1.6"` tries walks and prints how they went; `"kind='slam'"` a strike; `"strike='slam',way=-1"` a strike while it walks right; `tune slam 60` searches for a better one.
- Hips: five small deep muscles that turn the thigh outwards were added (`DEEP` in `shell.py`). The human muscle model leaves them out; without them a lifted leg swings out of control.

Not yet: walking forwards, turning, hitting something, designing muscles, training movements. "Shoot at it" opens the test range, which always uses the game's own body.

## Twenty skeletons

`skeletons/index.html` shows twenty mixed bodies, thirteen of them (1 to 4, 6, 7, 11, 13 to 16, 18, 20) with muscles and a proposed attack profile. The designs are in `../creatures/twenty.py`, one function each; the parts and joints they are put together from are in `../creatures/bones.py`. Whether a bone counts as resized or reshaped is worked out from what was done to it. New pieces, joints that were changed and places where animals were merged are marked by hand.

- `python creatures/twenty.py` (or with numbers, `twenty.py 4 11`) rebuilds the bones for the sheet; `python lab/skeletons/build.py` then redraws the small pictures at the top. Both need the animal library's folder (`MUSCLELAB_ANATOMY`).
- The Centaur and Horse on hands are built on a whole horse skeleton, and the Snake's jaw hangs from a garter snake's jaw bones. Crocodile man has an alligator's neck, head and jaws. `python creatures/real.py` takes them out of the anatomy library once, into scratch. Crocodile man's tail, Turtle man and the Snake's back still use stand-ins. `creatures/turtle.py` holds a Turtle man on real turtle bones, set aside.
- `python creatures/muscles.py` (or with numbers) rebuilds the muscles for the sheet and prints how strong each joint is. One function per body in `../creatures/muscles.py`; how a muscle is carried on to a changed skeleton is in `../creatures/flesh.py`. Human muscles are the real shapes, held to the bones they grow on. Ostrich, greyhound and horse muscles are spindles along measured lines of pull. The greyhound and horse measurements are read from the scratch folder `godot/tmp/bones/`, which is not in the repository.
- The strength number is the most a joint's muscles can turn it, against what standing still asks of it. An estimate: body weight is guessed from muscle weight, and no muscle has moved these bodies in the physics yet. Under 1 it cannot stand, over 3 it should be able to run.
- `python creatures/stride.py` (or with numbers) works out a first walk for each of the thirteen and writes `skeletons/wNN.js`, which the sheet plays. Run it after `twenty.py` and `muscles.py`. The walks are planned: a foot pattern, the sway of the weight that fits it, limbs that reach their marks, and what each joint then needs against what its muscles can give. No muscle drives these planned walks; `drive.py` below does that. The numbers per body are in `GAIT`. Muscles thickened so that a body can carry its walk are listed in `GROW` in `../creatures/flesh.py`.
- `python creatures/drive.py 1 3 18` prepares those walks for the physics, and `python creatures/drive.py try 20 10 1 3 18` tries each for 20 seconds with 10 different small pushes at the start. The bodies move by their own muscles, with nothing holding them up. Limbs collide with each other and with the trunk, neck and head, but not with their neighbours across a joint; the shapes for that are in `drive_touch.py`, and `python creatures/drive_touch.py 2 11` lists the pairs left out. Out of 24 tries of 20 seconds, 1, 2, 3, 6 and 18 stay up in 22 to 24, 15 in 22 and 11 in 4. Human heads weigh 4.6 kg, except on 2 and 15 (`LIGHT` in `stride.py`). `drive_film.py` makes the films in `out/`. Prepare a body again after rebuilding its muscles or walk.
- `python creatures/taped.py 1 3 6 15 18` records a few steps of those physics walks as a loop, `skeletons/pNN.js`, which the sheet plays (list the bodies in `TAPED` in `index.html`).
- `python creatures/posed.py 1:9 7:9` (body : frame of its planned walk) writes a body as a mesh for the game's shaders, and `godot --path godot res://bench/body_photo.tscn -- <folder> 1,7` photographs it in one of the game's halls. The sheet's copies are `skeletons/artNN.jpg`, 1200 x 900. The bodies are not in the game.
- `skeletons/attacks.js`: the attack profiles (role, plan, moves with reach and warning, weak spot, threat 1 to 5). Design only. Every attack has a warning you can see.
