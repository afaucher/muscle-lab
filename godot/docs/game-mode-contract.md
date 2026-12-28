# Replacing the placeholder game

The template runs any game that implements `GameMode` (`scripts/flow/game_mode.gd`, `docs/SPEC.md` section 6). The menus,
lobby, load barrier, drop-in, results, rematch, builds and releases don't change when the game does.
`scripts/test_support/stub_mode.gd` is the contract at its smallest (about 120 lines): read it first.
The worked example is Rally, the template's placeholder, which `new_project.ps1` removed from this repo. Read it in the
template: [`scripts/game/rally/`](https://github.com/afaucher/Godot-multiplayer-template/tree/main/scripts/game/rally),
with its tests [`test_rally_rules.gd`](https://github.com/afaucher/Godot-multiplayer-template/blob/main/tests/test_rally_rules.gd),
[`test_net_ball.gd`](https://github.com/afaucher/Godot-multiplayer-template/blob/main/tests/test_net_ball.gd) and
[`test_net_goal.gd`](https://github.com/afaucher/Godot-multiplayer-template/blob/main/tests/test_net_goal.gd).

## Start a new game

1. `scripts/game/<your_game>/mode.gd` is the skeleton `new_project.ps1` wrote: four dots on a ring, steered with move
   left / move right, with a fixed-time match.
2. Grow the skeleton into your game. Keep `pwsh ./test_runner.ps1 -TestAll` green as you go:
   `test_game_mode_contract` checks your mode on every run.
3. Your input actions go in `InputSetup.ACTIONS` (`scripts/app/input_setup.gd`). Settings > Controls lists them and
   rebinds them, with no other work.

## The contract, method by method

| Method | Where it runs | What to do |
|---|---|---|
| `id()`, `display_name()` | everywhere | The registry key (`ModeRegistry.MODES`) and the lobby's name for it. Event kinds are `"<id>.*"`. |
| `options_schema()` | lobby | `[{key, label, type: bool / int / enum / float, default, min, max, choices}]`. The lobby builds the host's controls from it and replicates the values. |
| `profile_schema()` | lobby | Extra per-player fields (a loadout). `[]` for none. |
| `build(seed, opts, seats)` | every machine | Build the match from these inputs only and return its root node. The same inputs must give the same match: use `RandomNumberGenerator` objects seeded from `seed`, never `randf()`. `build()` runs **before its root is in the tree**: no `get_tree()` or `get_viewport()` there (use the root's `ready`). `test_game_mode_contract` builds each mode five times (three off-tree, then the solo match and its late-join twin), so heavy work (meshes, navigation) is paid five times per test run. Threaded work (`WorkerThreadPool`) is fine. |
| `checksum()` | every machine | A string summarising what `build` made. The barrier compares it, and a machine whose checksum differs is kicked ("Desync"). |
| `start(at)` | every machine | The match runs from shared-clock time `at` (`Net.host_time()`). |
| `tick(dt)` | every machine | Every frame. Simulate the seats with `Net.resolves(seat)` true, stream them (`Net.stream().set_local`), and show the others from `Net.stream().puppet(seat)`. `Net.owner_of(seat) == 0` means a bot plays it. |
| `host_tick(dt)` | host | Host decisions: scores, the end of the match. |
| `on_event(from, kind, data, stamp)` | every machine | Your `"<id>.*"` events, from `Net.request()` (sent to the host) and `Net.broadcast()` (sent from the host). On the host, both reach its own `on_event` synchronously (from = 1). Before acting on a request for a seat, check `Net.speaks_for(from, seat)` (`docs/networking.md` section 5, shape 3). |
| `on_seat_changed(seat, owner, epoch)` | every machine | Someone dropped in or out: hand the seat's actor over in place. Drop the old local stream and set the new epoch. |
| `late_join_state()` / `apply_late_join(state)` | host / joiner | Everything a fresh machine needs to show the match as it is now. The contract test checks that a round trip gives the same `checksum()` and `public_state()`. |
| `make_bot(seat)` | host | The one bot behaviour (no difficulty levels). Every seat no human holds is always played by it. |
| `is_over()`, `results()` | host | `results()` returns `{outcome, winner_seats, placements, stats: {stat_id: {seat: value}}, length_s}`. |
| `public_state()` | every machine | What the HUD reads. Include `time_left` to get a countdown clock. |
| `autopilot` (a var, optional) | every machine | When true, this machine's own seat is steered by the bot behaviour. `--auto-play` / `run.ps1 -AutoPlay` set it, so hands-off runs and `--shot-at` screenshots play themselves. The skeleton and Rally have it; without it `--auto-play` does nothing. |
| `stats_schema()` | results board | `[{id, label, better: "high" / "low", format}]`. The board highlights each stat's leader. |
| `hud_scoreline(state)` | HUD | One `{label, value}` per seat for the strip at the top. |

## Networking a new thing

Read `docs/networking.md` sections 3, 5 and 8 first. Every new thing is exactly one of four shapes:

- **Scheduled effect.** Broadcast `{params, start_t}` once; every machine runs the same pure function of the shared
  clock. Rally's ball works this way.
- **Owned actor.** Its owner streams it; everyone else interpolates it. Other machines change it only through verbs
  that its owner applies. Rally's paddles and the skeleton's dots work this way.
- **Host-arbitrated object.** Clients send requests; the host decides once and tells everyone. Rally's goals work this
  way.
- **Cosmetic.** Local only, with its own RNG.

### Streaming an owned actor

`build()` registers the stream's fields once with `Net.stream().configure([...])` (see the header of
`scripts/net/session/net_stream.gd`). Each field has a `kind` (how it is sent) and an `interp` (how puppets blend it):

| kind | Sent as | Range |
|---|---|---|
| `mm` | signed 24-bit millimetres | about ±8,388 m. A larger or wrapping world must rebase positions itself |
| `angle` | 16 bits | radians, wrapped to ±π |
| `u8` | one byte | 0-255 (flags, a small enum) |

`interp` is `hermite` (position, with `"vel": "<field>"` naming its velocity field), `linear`, `angle` (the short way
round) or `step` (no blending). There is no vector or rotation kind yet: send a 3D position as three `mm` fields (plus
three for velocity), and an orientation as angles (heading, pitch, ...).

A puppet is shown about 100 ms behind the shared clock and glides through late or lost packets. To make it jump
instead of slide (a respawn, a deliberate warp), stream a field named `tp` (`u8`, `step`) and add 1 to it on the
jump: the buffer empties and the puppet snaps. Keep a packet under the MTU: `NetStream.MAX_ACTORS` actors of a few
fields each.

Every class under `scripts/game/` declares `net_fields()`, classifying every script variable as `SPAWN`, `OWNER`,
`PRIVATE` or `LOCAL` (`tests/test_net_contract.gd`). Game code never touches the network directly: it uses `Net`
(`scripts/net/session/net.gd`) and `Session`.

## Tests to add for a game

- A rules test with no networking, in one process (like Rally's `test_rally_rules.gd`).
- A `NetTest` for each networked shape. Run it under `off` and `coast` (add `rough` for anything moving), with 2-3
  processes, and check that every machine agrees within a measured tolerance (like Rally's `test_net_ball.gd` and
  `test_net_goal.gd`).
- New screens or HUD widgets go in `UiFixture.CASES`, so the layout, focus and visual tests check them.
