# Changelog

All notable changes to this project are written here, newest first ([Keep a Changelog](https://keepachangelog.com/en/1.1.0/)).
Every change adds a line under **Unreleased** (Added / Changed / Fixed / Removed). `release.ps1 -Bump` moves them under
the new version and the section becomes the GitHub release notes.

## [Unreleased]

### Added
- Bullets go through flesh. Each kind of round has its own reach: pistol 16 cm, machine gun 34 cm, shotgun pellet 7 cm; exploding rounds burst where they land. Bone slows them, torn muscle half as much as whole, and a pistol or machine-gun round with push left goes on into whoever stands behind.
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

### Fixed
- Shots at a demon standing at an angle pushed and tore up to 45 degrees off the line you fired along.
- Guns lying about no longer show through doors, walls, crates and steam. Bottles, bullet marks and steam are drawn in the right order.
- The hall no longer opens with black smoke left over from loading.
- Blood flies as drops, not little blocks or beads, head shots too. Bone and stone break into ragged splinters of eight shapes that point the way they fly.
- Finding what a bullet hits takes a seventh of the time.
- A demon lying with its head against a crate no longer thinks it can see you through it. It lay there out of reach and the hall never cleared.
