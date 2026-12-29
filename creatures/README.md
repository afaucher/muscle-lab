# Creatures

A prototype: cut up copies of the muscled body, join them into something else, and let its own muscles hold it up and walk it.

| File | What it does |
|---|---|
| `splice.py` | The cutting and joining. A limb brings the ribcage or pelvis it is anchored to; a muscle that loses one end is tied to whatever bone is there instead |
| `beasts.py` | The four creatures: `crawler` (six arms), `centaur` (four legs), `ogre` (four arms), `brute` (long arms, short legs) |
| `check.py` | An uncut copy has to match the original: every muscle's length and force |
| `hold.py`, `run.py` | Standing, for any number of hands and feet |
| `gait.py` | Walking: makes an animation, then has the muscles follow it |
| `search.py` | Tunes a walk; the best settings are kept in `walks/` |
| `record.py`, `film.py` | Works out a clip for the Godot scenes `beast_photo.tscn` and `beast_film.tscn` |

The two to take further are the `crawler` and the `brute` (Alex, 28 December 2026). The ogre and the centaur stay as they are.

Where it stands (28 December 2026), each start nudged differently, none used for tuning: the crawler was still walking after 12 seconds in 4 of 8 tries, the centaur in 0 of 8 (it lasts about 8 seconds). The ogre stands and cannot walk. The brute holds itself on hands and knees. All of them walk with muscles 1.6 times a person's strength and firmer joins between the copies.
