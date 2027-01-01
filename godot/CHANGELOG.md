# Changelog

All notable changes to this project are written here, newest first ([Keep a Changelog](https://keepachangelog.com/en/1.1.0/)).
Every change adds a line under **Unreleased** (Added / Changed / Fixed / Removed). `release.ps1 -Bump` moves them under
the new version and the section becomes the GitHub release notes.

## [Unreleased]

### Added
- Four-armed man can hold a weapon in every hand: four pipes, four pistols, or two of each. Pistols fire two at a time and the other pair takes over while they reload; pipes swing in turn. His lower arms can be broken and shot off, and a hand that is lost drops what it held (`tests/test_four_weapons.gd`).
- Seven lessons in the trainer: swinging a pipe (`club`), and for a body with lower arms `low_rake`, `low_overhead`, `low_backhand`, `low_jab`, `low_club` and `crawl4`, a crawl in which each pair of arms pulls in its own time. Each kind of body uses the blows it has learned itself.
- Each kind of body says what it is made of in one file, `body.json` in its own folder: legs, hands, heads, what each arm can land, what it has left when cut in two, and how often it comes (`tests/test_bodies.gd` checks them all). The game's scripts do not read all of it yet.
- The game reads each body's `body.json` for its arms, blows, loads of weapons and when it comes in waves; no script names the Four-armed man any more. `GUEST=four_arms` in the environment brings him every time.
- Four-armed man can turn up in a wave from the second hall on, one at a time. He strikes with all four arms. His body is in `bodies/four_arms` and in the packaged game.
- Different kinds of body can be in one game, each on its own muscles and movements (`tests/test_two_kinds.gd`).
- The trainer (`coach.ps1`) practises several lessons side by side, and bodies listed in `coach/bodies.txt` as well as the human.
- `trial.tscn` can measure Four-armed man as an enemy (`four arms`), and `native/tune/blows.cpp` can practise blows with the lower arms (`low_rake` and so on).
- Demons come in more different heights, from 85% to 115% (was 94% to 106%), so their heads are no longer all in one line across the screen. Their heads also turn, nod and tilt by themselves as they come.
- `tools/trailer.py` films the trailer's shots in the game's own scenes, out of sight, and `tools/trailer_cut.py` edits them together with sound.
- `lab/push_map.py`: which pushes a body recovers from. It is pushed on the chest from eight sides, harder and harder, standing, walking and running, twelve times each, and the result is drawn as a map. It can also push one shoulder, which twists him, or trip him.
- `lab/learn/`: a trainer on the graphics card. A body practises getting up thousands of times at once, on its own muscles, and it stops by itself while a game is open. First tried on Four-armed man; not in the game.
- Four-armed man gets up from the floor by himself in the test range, with a movement he learned (`creatures/four_arms_getup.bin`). He got up from 96 of 96 falls and still stood 5 seconds later in 93. When the game has him walk at once he often falls again: 14 of 24 in its own test. A body without such a file gets up as before. The game's library is rebuilt, the first with the scratch-list fix of the muscle solver.
- Human heads on the mixed bodies weigh what a head weighs, 4.6 kg instead of half a kilo, and the walks were tested again with them. Ostrich and Long neck keep light heads, since their necks cannot hold a real one; the Centaur now falls in most of its trials (review sheet only).
- A body with a joint that the floor movements have no firmness for is refused with an error, where the joint used to hang limp unnoticed. A second pair of arms now crawls along with the first.
- Four-armed man stands, walks and takes shots in the test range, as a real enemy with the game's own physics, face and wounds. Start the range with `body=four_arms`. Not in the game or in its builds.
- The hospital ward, the first room of the campaign (`ward.cmd`; not in the menu yet): a 36 m ward with two places to fight from, somebody behind a curtain whose shadow turns to follow you, curtains you can shoot through, one that drags itself along under the beds, and three kinds of cover. Who comes and when is a list at the top of `scripts/ward_stage.gd`.
- The ward is lit only by what you can see (ceiling panels, moonlight between the planks, the lift, bedside lamps), with shadows under the beds and the panels mirrored in the floor. Tiles, ceiling, vinyl, sheets and curtains have real relief; curtains have pleats and a net along the top.
- The barricade by the lift, the second room of the campaign (`barricade.cmd`; not in the menu yet): a corridor packed to the ceiling with furniture, with somebody shooting at you through a gap in it, others coming from the porters' room and from behind you, and a mattress beside the gap that falls over once it has been shot through. When it is quiet the kitchen doors open.
- `-- trial [seed]` after a campaign room's scene (`ward.tscn`, `barricade.tscn`): a stand-in player goes through the room by itself, without a window, and says what happened when.
- Bullets carry energy, and muscle, bone and soft organs each soak some of it up; what a muscle soaks up is what tears it. A pistol round mostly stays in the chest, a machine-gun round goes through and on into whoever stands behind, and exploding rounds burst where they land.
- `peak_test.tscn`: plays the game by itself and lists the worst frames and what each was doing.
- `gpu.cmd`: what the graphics card spends its time on, one effect at a time. It measures at the window size and edge smoothing you play with, and says so when another program was using the card. While you play, `coach/frames.jsonl` now also gets a line every ten seconds, slow or not.
- Pictures of the thirteen mixed bodies with muscles in the game's halls, and the physics walks of three of them, on the review sheet. None of them is in the game.
- The Centaur's and Ostrich's planned walks no longer push their legs so far into their own bodies, and the Centaur's hind legs match (review sheet only).
- Ostrich, Backbend, Centaur and Long neck walk in the physics too, and play on the review sheet; the Centaur still falls in about half of its 20-second trials. Backbend's right shin no longer faces the wrong way, and its thigh muscles straighten the knee instead of bending it.
- `native/tune/steer.cpp`: draws a get-up as key poses, plays it on any body from many falls, says how each try ended and tunes the rest in short bursts. A body with a second pair of arms can now push, lean and step with them on the floor (test range only).
- Three mixed bodies (Four-armed man, Opening rib cage, The divider) walk in the physics on their own muscles, slowly, and their limbs can no longer pass through each other or the body. In the Lab only, not in the game.
- Four human muscles on the mixed bodies now pull from the right place, among them the big one at the front of the thigh, which started mid-thigh instead of at the pelvis (review sheet only).
- Leaper, Hanging strider, Ceiling hanger and Crocodile man are now strong enough for their walks: a few muscles are thicker (review sheet only). The folded one still is not: its hips need new muscles.
- Long neck's head moves like a snake's while it walks: out to one side, a pause, across to the other, a pause, with the face kept forwards (review sheet only).
- The bird neck of Ostrich and Long neck was built back to front: its bones face forwards now, it turns where its first bone begins, and it weighs about a third less (review sheet only).
- The coach can train other bodies in the same queue as the human: list them in `coach\bodies.txt`, and their lessons are called `four_arms/up` and so on.
- The Hanging strider's arms no longer pass through its legs as it walks: the body sways away from each leg and the arms hang clear (review sheet only).
- The Hanging strider no longer has a loop of chest muscle standing off its ribs (review sheet only).
- A first walk for each of the thirteen mixed bodies with muscles, playing on the review sheet, with how hard each works its joints. Planned movements, not yet driven by muscles, and not in the game.
- Crocodile man now has a real alligator's neck, head and jaws, with the muscles that work them, and stronger arms to carry them (review sheet only).
- The trailing legs of the bird and greyhound bodies are now as strong as they should be: their mirrored bones were inside out, which pulled the muscles into them (review sheet only).
- Muscles on the mixed bodies no longer sag when a limb is held far from a standing pose: they pull straight between their ends, round the bones (review sheet only).
- The Centaur and Horse on hands are now built on a complete horse skeleton, and the Snake has a real snake's jaw joints and second row of teeth under its human face (review sheet only).
- Muscles for thirteen of the twenty mixed bodies, with how strong each joint is, and a proposed attack profile for each. On the same review sheet, not in the game.
- Twenty mixed bodies as skeletons, not in the game: a review sheet you can turn, with every joint, changed bone and join marked (`lab/skeletons/index.html`).
- The crab, in the Lab only (`lab.cmd crab`): a shell on eight human legs, with arms for claws and two heads on long necks for eyes; its muscles hold on to walls inside the shell. It walks sideways, strikes (Slam, Claw) and strikes while it walks, in the physics with its own muscles: the buttons at the bottom of the window play it, and work it out again when its body is changed. Its hips have the small deep turning muscles that the human muscle model leaves out.
- The Lab (`lab.cmd`, not in the game): turn a body's joints, see what every pose costs its muscles, resize its bones, shoot muscles out and string poses into a movement. The body is a file that can be edited from outside while the window is open.
- A main menu, settings, controls you can change, a pause menu and a results board, from the
  [Godot multiplayer template](https://github.com/afaucher/Godot-multiplayer-template). Playing together is not switched on yet.
- Demons cut off at the waist: they drag themselves along on their hands with their guts trailing behind, shoot from the floor and go for your ankles. They learned that crawl themselves.
- The two-headed demon, from the third hall on. Both heads have to go. The dead one hangs there, dark and slack; the other gets furious, throws its gun away and runs at you.
- A demon that runs at you keeps coming: one hand goes out for your shoulder, it stops itself on you, and the other hand is already swinging. It learned to find its feet afterwards by itself.
- Demons shamble. Every step throws them about differently, their heads loll, and they stall and lurch, so you can no longer aim where a head is going to be.
- `threat.cmd`: a stand-in player with your aim fights every kind of enemy and reports how dangerous each one is.
- Exploding rounds and the shotgun can blow a demon in two at the waist. The top half keeps coming.
- One decision tree for every kind of body: each body says what it has and what it knows, and the tree skips the rest.
- The trainer practises coming to a stand in front of someone out of a run.
- Gamepad controls.
- The run he starts with falls half as often; practice now rewards getting up to speed, and compares him with the recording only once he is up to speed.
- He really runs at you now, some of the time: bold ones most, careful ones least. He can still trip.
- Running is judged by average speed, getting up to speed, holding it and how often he finishes, and the copied run by how much it looks like the recording.
- The trainer branches out when a skill is stuck, keeps useful failures to start from, and practises running from the middle of a run.
- The game runs as a packaged Windows build.
- Spare rounds on the screen; light from lamps you can see and one under your gun; real relief in walls and floor.
- `mingw32-make -f godot/native/Makefile trainers` builds the trainers for walking, crawling and blows. The new ones have the faster muscle solver: 12 to 29% less processor time for the same tries.
- The usual walk is practised as the game plays it: a lurch at every step, and knocks, other ways of carrying the arms and stops all at once. Its files are marked by the new rules (`marks 5`), so a walk that copes better can replace the one in the game.

### Changed
- The loose scenes in `godot/` are sorted: the game and its rooms in `scenes/`, test and picture tools in `bench/`, the Lab beside its scripts. None of the tools is packaged any more; most used to be. `play.cmd` is in the main folder, and the launchers for single rooms and tests are in `launch/`.
- The two-heads check is a test (`tests/test_two_heads.gd`) and runs with the others.
- Each body names its own practice lessons in its `body.json`, and `coach.ps1` gives it those. Every body used to get all the human's, and lower arms were a special case in the coach.
- Demons hit sooner: one that walks up draws its arm back during the last steps instead of stopping first, so a blow comes about a second after it reaches you with a pipe and two with claws. One that runs at you brakes earlier and more often stays on its feet.
- Demons waiting their turn close to you no longer scream, unless they have just hit you.
- Enemies with guns aim at the middle of what they can see of you over your cover, and no longer shoot a few degrees low once they have turned to face you. They hit more often: in test waves, pistols and machine guns took clearly more of your life.
- The trainer's newer run, shamble and hurried walk ship with the game. Over 9 m in the game the run goes 2.3 m/s (was 1.7), the shamble 0.66 (was 0.53) and the hurried walk 0.78 (was 0.69). The run fell in 6 of 72 tries and the hurried walk in 4 of 48, the walk a little more often than before.
- The trainers are rebuilt for the new running grip and step planning. Every walk, run and limp keeps its settings but is marked again, and the ones in the game were marked on 100 tries each.
- Everything about each of your guns (damage, magazine, sound, kick, looks) is in one table, `player/guns.gd`, instead of about thirty lists in ten files. Nothing plays differently.
- A temperament is one line in a table and a move is one small script, so either can be added without touching the rest. Demons behave exactly as before.
- Pushed while standing, a demon weighs up staying as he is against stepping with either foot, by where he will be falling when that choice is finished, and moves only if that is better. He may change feet early in the push, steps up to 60 cm back and 70 cm sideways, quicker and with the foot higher, and goes on until he is safe. Before, he took one quick step of at most 32 cm back, chosen by the nearest spot, and then walked on as usual.
- While walking, a demon counts how his body is turning over, not only how fast his weight moves, when he chooses where to put a foot, so his arms and swaying chest no longer carry him past it. Only turning that is out of the ordinary for him counts, so a limp keeps its own way of stepping. When the spot is out of reach he takes the step sooner and faster. A limp on a knee that cannot hold is left as it was learned.

### Fixed
- Demons with a pistol hold the same pistol as yours, where they had a few plain boxes. Their rifle has its magazine.
- Demons hold what they carry: fingers and thumb close round the grip or the pipe, the index finger lies at the trigger, and on a long gun the other palm is up under the barrel. Hands used to stay open beside it.
- Reloading the shotgun puts in only the shells that are missing (or that you have left), and topping up takes less time. From empty it still takes 3.2 seconds.
- A runner who is twisted more than 15 degrees off his line, by a push on one shoulder or a trip, slows down, runs the way his hips face and curves back. Pushed on one shoulder he stays up in 56% of tries, from 49%; tripped hard (45 N s), in 76%, from 62%.
- While running, feet grip the floor against twisting, not only against sliding. A runner lands on his toes, and he spun on them a little each stride until he faced well off his line, caught a toe and fell. Runs nobody disturbs now last in 94% of tries, from 68%; pushed while running (60 N s) he stays up in 69%, from 38%.
- While running, a demon no longer leaves out what his swinging limbs do by themselves when he works out how to move his feet, weight, chest and hips. Pushed while running (40 N s) he stays up in 69% of tries, from 49%. Runs nobody disturbs end in a fall a little less often: 23% in place of 27%.
- The report card's shove is a real push on the chest (40 N s, half a metre a second for a man of 84 kg). It used to make him flinch without pushing him, so nearly everyone passed: the human goes from 24 of 24 to 12 of 24. Shove scores from before this say nothing about balance.
- Blows are practised with arms that stop at the head and trunk, and floor movements with arms that may pass the trunk and thighs, both as in the game.
- Practice for getting up searches four of its settings (when to rise, when to wait, and the time and firmness of sweeping an arm round) over sensible ranges. They had been given the range of a joint angle, -60 to 180.
- `threat.cmd` runs again: the stand-in player's test would not start since shotgun pellets were spread over several frames.
- Every practice try of a walk starts from a clean body. What the last try left behind used to carry over, so the same walk was marked differently from one check to the next.
- The trainer built with the new compiler crashed while practising running: a scratch list kept per thread was freed twice when the thread ended. It is an ordinary list now, in the source the game shares.
- A shotgun blast to the head no longer holds one frame up for 30 to 40 ms: the pellets land three a frame. The first bone chips are made while loading.
- `peak_test.tscn` counted its own stand-in player, up to 30 ms a frame, as the game's time. The slow-frame log now also times your own movement, the poses and the warnings.
- Demons keep the time of their own bodies: the sway of their arms, how fast they notice you, duck, aim and are held back no longer depend on your frame rate. At 60 frames a second their arms and sway move about 1.7 times as fast as before, which is the speed the trainer grades.
- A demon that comes back from the dead has forgotten its last life: no waiting out old ducks, weaves and shots. So demons whose bodies are used again weave as they walk at you, as new ones always did, and about one in six of them trips on the way (it was one in eighty).
- Torn and two-headed demons bump into the walls where the walls are: they used to be set before the demon was turned or grown.
- A blow trained on this PC is used only if it lands more often than the one that came with the game. The same for getting up and crawling.
- A demon no longer starts with the lean and height of its last life, and its physics is freed with it.
- The Lab works a movement out again when any file it depends on has changed, and `gameexport.py` finds the muscle shading again.
- Demons with pistols stood aiming at you for ever and hardly ever fired. Gunmen turn to face you in less than half the time, raise a pistol while they turn, no longer fire a long gun that has jammed against their own arm, and open fire sooner and from further away.
- Freezes in a fight: 0.3 s at the first head shot, 0.2 s at the first limb shot off, 3 s the first time one was cut in two, 0.15 s for each demon that came in with a rifle or shotgun, and 0.05 s when a dead one's body was used again. All of it is now made while loading, or out of sight.
- Every demon made its own copy of all the meshes and shaders. They share one, and loading is about a quarter shorter.
- Everything froze for about a second when more demons were about than there were bodies ready: the longest dead one is used again instead.
- A blast looks only at the muscles within its reach, and finds exactly the same ones, four to nine times as fast. A shotgun to the head could hold a picture up for about 80 ms.
- Choosing the muscles for a step skips the joints a muscle does not cross: a walking demon's physics takes about a quarter less time again, and picks the same muscles to within a ten-thousandth.
- `demon.windows.dll` is built with a newer GCC for processors with AVX2 (Intel from 2013, AMD from 2015; some cheap Intel ones never had it). A tick takes about a quarter less time and the slowest ones over a third less. The game no longer starts on older processors. `godot/native/Makefile` builds it.
- The physics takes a quarter to a third less time, in the game and in the trainer, and does exactly the same.
- Shots at a demon standing at an angle pushed and tore up to 45 degrees off the line you fired along.
- Guns lying about no longer show through doors, walls, crates and steam. Bottles, bullet marks and steam are drawn in the right order.
- The hall no longer opens with black smoke left over from loading.
- Blood flies as drops, not little blocks or beads, head shots too. Bone and stone break into ragged splinters of eight shapes that point the way they fly.
- Finding what a bullet hits takes a seventh of the time.
- A demon lying with its head against a crate no longer thinks it can see you through it. It lay there out of reach and the hall never cleared.

### Removed
- Four finished one-off checks: `cut_test`, `flicker`, `order_test` and `two_film`.
- Dead code: 30 old trainer programs (59 MB) with the `train.cmd` and `tune.cmd` that ran three of them (`coach.cmd` does the training), test programs nothing built, replaced creature scripts, a limp the game never loaded, and functions and constants nothing used.
