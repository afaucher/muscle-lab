# Decisions

Append-only: decisions made by the project owner, newest last. Proposals are labelled "proposed" until they are
decided here.

| Date | Decision |
|---|---|
| 2026-12-05 | No CI and no Steam uploads: tests and releases run locally, and builds ship as GitHub Release archives. |
| 2026-12-05 | Steam app id 480 (Spacewar) always; no rich presence. `LOBBY_GAME_KEY` keeps each game's lobbies apart. |
| 2026-12-05 | Windows and Linux builds; no Steam Deck–specific work. |
| 2026-12-05 | The placeholder game must be easy to replace: `GameMode` is the seam, the template's tests use the stub, and `new_project.ps1` removes the placeholder. |
| 2026-12-05 | 4 seats, every one always played: bots fill empty seats; one bot behaviour, no difficulty levels. |
| 2026-12-05 | Drop-in play: a player joining mid-match takes a bot's seat at once, with no waiting for the round. |
| 2026-12-05 | Networking is optimized for smooth play under high lag (owner authority, interpolation, scheduled effects, host arbitration with a grace window; `docs/networking.md`). The code is extracted, not forked: `scripts/net/core/` copied from babamech with its provenance recorded (`docs/net-provenance.md`), and a new, small session layer. |
| 2026-12-05 | Scripts are PowerShell only (no `.sh` twins). |

## Open for the owner (proposed)

- **Visual-test warning tolerance.** Under `-Visual` on Linux (xvfb), the runner ignores the V-Sync `WARNING:` the
  display server prints, and only in that mode. This is a narrow exception to "a warning fails the test". Proposed:
  keep it.
- **Graphics quality settings** (babamech's `GraphicsQuality` and the integrated-GPU relaunch) were left out, because
  the template is 2D. Proposed: add them only if a game made from it needs them.
- **Split `net_session.gd`** (about 1,050 lines against the target of 600) when it next grows. Proposed: move solo and
  pause, and the Steam lobby glue, into their own files.
- **Vector and rotation stream kinds.** A 3D game had to send position and velocity as six `mm` fields, and its
  orientation as hand-picked angles. Proposed: a `vec3` kind (three `mm` with Hermite blending) and a `quat` / `dir`
  kind (slerp), in `NetStream` and `NetPuppetBuffer`, with tests under coast and rough.

## 2026-12-30: the crab waits for its own level

- **Held:** the crab learns nothing new for now (turning and hitting a target come later).
- **Levels:** they will be redesigned, with more variety. One will be designed for the crab, around how it moves.
- **Measured for that level:** walking, the crab covers 2.8 x 2.0 m and is about 1.4 m high. It goes sideways at 0.6 m/s, reaches about 1 m
  in front of its middle and cannot turn yet. In the present halls it fits from the far end to the player in all but
  the Boiler hall, which a row of crates blocks. It does not fit the 2 m passages between halls.

## 2026-12-30: how the mixed bodies attack

Decided so far (the rest of `lab/skeletons/attacks.js` is a proposal):

- **Four-armed man:** carries up to four weapons.
- **Opening rib cage:** tries to get close and attacks with the small skull.
- **Backbend, Crocodile man:** melee only.
- **Leaper:** stays under cover until it is close enough to leap.
- **Ceiling hanger:** hangs from pipes with weapons in its lower hands.
- **One of them runs at you with a barrel.** Proposed: the centaur.

## 2026-12-30: Horse on hands keeps the horse's skull

The whole head and neck are the horse's. The human head with a stretched face is dropped.

## 2026-12-30: Turtle man is not for the game

Paused. A version on real turtle bones is kept in `creatures/turtle.py`; the review sheet shows the old one.

## 2026-12-31: Campaign rooms are designed in the game, one at a time

- **The ride** (`story/scene1/`) settles size, entrances and order only. Surfaces, furniture, signs, windows and where things stand are designed per room in the game.
- **An inventory per scene** (`story/scene1/INVENTORY.md`) lists what each room uses, so themes can be seen and repeated or contrasted.
- **Cover varies:** some low, some soft (it gets shot through), some tall and narrow.

## 2027-01-01: Hospital route goes through a barricade and the kitchens

- **Why the basement:** the lift goes to the ground floor, as the signs say. The corridor to Administration is barricaded from the other side, so you go round: kitchens, kitchen stairs, morgue, boiler room, service lift up behind the barricade.
- **The laundry is dropped.** The kitchens replace it.

## 2027-01-01: which bodies come next

- **After the Four-armed man:** the Leaper and the Ceiling hanger. Both will have unique motions.
- As many of the Four-armed man's behaviors as possible go into the shared trainer and into the game.

## 2027-01-01: Heads spread up and down the screen by size

- **Sizes run from 85% to 115%** (was 94% to 106%). Upright heads sat in a 17 px strip at 4 m and farther; now about 36 px. Two-headed ones keep their own size. The gunman at the barricade's gap and the one under the beds stay within the old range, so that they fit.
- **The neck wanders by itself**, out of time with the steps. It is for looks: it does not move the head up and down much.
- **Left out:** a slow bow of the trunk over several steps. It moved each head about 11 cm but slowed the walk.

## 2027-01-01: Gunmen shoot at what they can see, and may be harder

- **They aim at the middle of what shows** of you over your cover, not always at the middle of your body. When nothing shows they shoot at the cover.
- **They correct their own aim.** After turning to face you the gun settled 2 to 4 degrees low, which put most shots from across a room into the cover.
- **The halls may get harder from it** ("Let them be harder"). Nine waves of three each, before and after: pistols took 0.44 of a life, now 1.23; machine guns 0.62, now 4.95 (two very bad waves; the middle one went from 0.45 to 1.80); shotguns 1.75, now 1.32, which is within chance.

## 2027-01-01: Demons hit sooner once they reach you

- **The arm goes back during the last steps**, not after a full stop. From 1.2 m to the first hit: pipe 2.9 s, now 1.4 s; claws 3.4 s, now 2.4 s (you standing still, one at a time).
- **Runners brake from 1.4 m** (was 0.6 m). It was the stop that felled them, not the blow. About a third still fall.
- **No screaming within reach**, unless it has just hit you.
