# Muscle lab

Muscle-driven pose matching: give it a target pose, and it works out which of 416 muscles to
activate, then simulates the body moving under those muscle forces alone.

## Play the shooting range (Windows)

Double-click `play.cmd`. The first run downloads Godot 4.7 into `godot/build/` (about 80 MB) and checks it; nothing is installed.

The game: four halls in a ring. Free look with the mouse, left button fires, right button or R reloads, 1-4 or the wheel change guns once you have found them (shoot a weapon or a case to take it). **Hold Space to get down behind cover** (you reload there, and can't shoot), C slows time (look down: you have a body now, and it is what they shoot at and get hold of; back away from one that has you and it comes with you), Esc opens the menu, L lowers the graphics, K switches between the lamps you can see and the old staged lighting, + and - set how many demons at once. For trying things out: B, P, G bring in a demon with bare hands, a pipe or a pistol; 0 hands you every gun; J brings in one with a shotgun, U one with a rifle, H one with a pistol and no legs, N clears the hall. The test range is in the main menu. Keys and gamepad buttons can be changed in the settings.

Click to fire. Right-drag to look around, wheel to zoom. **1** pistol, **2** exploding rounds, **3** machine gun (hold), **4** shotgun, **5** seize,
**6** shove (Shift shoves hard). **Space** slow motion, **F** freeze, **R** reset, **T** fire the same shots again, **Tab** peel a layer,
**G** show how hard each muscle is working. **E** changes the eyes. **W** makes it come at you and attack; **Q** changes what it carries (nothing, club, gun).
**+** and **-** add or remove a demon; **C** counts how many your PC can run.

Attacks are data: `godot/data/attacks.json` lists each one as arm poses with times. Add or edit one and restart the game.

## What is here

| File | What it does |
|---|---|
| `godot/` | The game. `native/src` is the physics and muscle controller in C++, `scripts` the scene, `shaders` the look. |
| `gamemodel.py`, `gameskin.py`, `gameexport.py` | Pack the body for the game: physics, muscles hung on moving bones, baked shading. Run in that order after `read_zanatomy.py` and `shader/` (`pack_godot.py` there writes `godot_verts.bin`; `gameexport.py` looks for it in `shader/`). |
| `muscle_pose.py` | The body, the poses and the controller. Add poses to `POSES`. |
| `attach.py` | Continues tendons that stop in mid-air on to the bone. Drawing only; forces are unchanged. |
| `live.py` | Plays the poses in MuJoCo's 3D window; you can shove the body with the mouse. |
| `strength_check.py` | How much weight each pose can hold before muscles run out. |
| `export.py` | Reruns every situation and rebuilds the data in `site/`. |
| `site/` | The web viewer. Run `python -m http.server -d site` and open localhost:8000. |
| `atlas/` | Muscle damage atlas: peel, shoot, seize, break. Serve it the same way as `site/`. |
| `muscles.csv` | All 232 muscles: attachments, layer, cover, connective tissue, strength per movement. |
| `breakbone.py` | Splits a bone mid-shaft with a loose joint. |
| `legtest.py` | What a leg loses when each muscle is shot out or seized. |
| `refit.py` | Fits the detailed BodyParts3D bones to the simulated skeleton. |
| `read_zanatomy.py`, `catalog*.py`, `atlasexport.py` | Build the atlas from Z-Anatomy. They were run in a Linux workspace and have its paths written in. |
| `stand.py` | Standing with the pelvis free: muscles and floor contact solved together. |
| `trials.py` | Shoves, squats and shot-out muscles while standing. |
| `gym.py` | 21 exercises: does the body use the muscle each one is known to work? |
| `strengths.py`, `strengths.csv` | Published muscle strengths, and the corrections to the supplied body. |
| `slack_check.py` | Finds relaxed muscles that are over-stretched and pulling. |
| `fetch_prior_art.py` | Downloads the open-source projects this builds on. |

## Setup (Windows, Python 3.10+)

    python -m venv .venv
    .venv\Scripts\activate
    pip install -r requirements.txt
    python live.py

## Known limits

- The posing viewer still holds the pelvis in place. `stand.py` frees it: the body stands and squats, but cannot step, so a shove topples it.
- The supplied body has over-stretched abs and some weak arm muscles; `strengths.tune` corrects both. The posing viewer's recordings were made before that fix.
- Collisions are off: limbs can pass through each other and the floor.
- Fingers and thumbs drift; large joints land within about 2 degrees.
- When a pose needs more strength than the body has, the controller can go unstable. With 2 kg in
  each hand, the bend and the kick do this and are left out.
- The torso and leg models have mismatched pelvises, so 316 tendon ends are extended to reach bone in the
  web viewer. `live.py` shows the raw model, where they still float.
- The spine half of the psoas stops at the pelvis instead of carrying on to the thigh; the source model splits it.
- Muscles are cables. The bulging shapes in the viewer are drawn from volume and length, not simulated.

Credits and licences for everything borrowed: [`THIRD_PARTY.md`](THIRD_PARTY.md).

## Training

Start `coach.cmd` and leave it. It practises in slices of a few minutes and picks the next skill by itself: whatever matters most, still fails often and is still improving. A result is kept only if it does better on tries it never practised on. When a skill stops improving it starts again from several different places at once (the best so far searched wide, a mix with its nearest relative, bold tries that were fast but fell, the hand-made settings, somewhere far off), compares them on the same starts and drops the weak ones; the working files are in `gaits/search/`. Half of the running practice starts in the middle of a run, and the speed asked for goes up as he manages it. `coach/status.txt` shows how things stand, and `coach/plan.txt` can steer it while it runs (the commands are at the top of `coach.ps1`). The game loads what was learned when it starts.

## How dangerous is each enemy?

`launch/gpu.cmd` opens the game for about a minute, turns one effect off at a time and prints what each costs your graphics card.

`launch/threat.cmd` lets a stand-in player fight every kind of enemy, alone and then as a wave, and prints a table: the share of your life each one takes, seconds and shots to put one down, how often the wave would have killed you, and how far off you are if you aim along a straight line at its head (below 1 you hit).

- The stand-in (`godot/scripts/gunner.gd`) uses the same view, trigger, reload and cover keys as you. It sees late, aims a little off, corrects, and picks a part of the body for every shot.
- It learns from you: when you play a developer's copy, `godot/scripts/aim_log.gd` notes each shot in `coach/aim.jsonl`, on this PC only. After 60 shots the stand-in takes on your aim, your pace and which parts you go for. Until then it is an ordinary player.
- A new enemy is one line in `KINDS`, at the top of `godot/bench/trial.gd`.

## How a demon decides

`godot/mind/mind.tscn` is a [Beehave](https://github.com/bitbrain/beehave) tree: open it in the Godot editor to rearrange it. The first branch that fits wins.

| Branch | What it does |
|---|---|
| Dead | Stays down |
| Falling | Throws an arm out |
| On the ground | Grabs your ankle, shoots from there, fetches a dropped gun, crawls at you |
| Weapon arm useless | Switches hands, or lets go |
| Shoot / Attack | Whatever this body can still do from here, weighted by its nature |
| Hurt and wary | Gets behind a block of stone for a few seconds |
| Move | Walks or limps |
| Go down and crawl | When it can stand but not walk |
| Scream | Nothing else left |

- `sense.gd` asks the body what it can still do. The tree never looks at single muscles.
- Each action is a small script in `godot/mind/moves/`: what it does, and `fits()`, whether this is the moment for it. `check.gd` asks that of the action after it in the tree. To add one: a script there, and its place in the tree. An action reports what really happened: a blow that misses or a walk that ends in a fall has failed, and the tree chooses again.
- `scripts/body_plan.gd` lists what each kind of body has (legs, hands, heads) and which moves it knows. The same tree drives them all and skips what a body doesn't know. A demon cut off at the waist is one such body, the two-headed one (`scripts/two_heads.gd`) another.
- Natures (reckless, steady, cautious, furious) are one line of numbers each at the top of `scripts/mind.gd`, and nowhere else.
- Attacks are data in `godot/data/attacks.json`. Limps are in `godot/data/gaits/`; the game also picks up better ones that `coach.cmd` leaves in `gaits/`.
- Getting up works from the floor with good legs, but not at the first try, and it often falls again when it walks off.

## Prior art

| Project | Use | Licence |
|---|---|---|
| MyoSim | The body used here | Apache 2.0 |
| MuscleMimic | Trained walking and motion controllers for this family of body | Apache 2.0 code; check each checkpoint |
| RLMuscle V2 | Volumetric muscles, 4 trained moves | None stated, so keep it to private experiments |
| MASS | The 284-muscle body RLMuscle builds on | Apache 2.0 |
| MS-Human-700 | Alternative 700-muscle body | Apache 2.0 |
| human-atlas (BodyParts3D) | Organs, vessels, real muscle shapes | MIT code, CC BY 4.0 meshes |
| Z-Anatomy | Muscle shapes, fascia and attachment areas in `atlas/` | CC BY-SA 4.0: anything built from it must carry the same licence. Its authors ask commercial users to contact them |

## Report card

Every movement is graded by the same test, in the game's own code. See [grades/README.md](grades/README.md).
