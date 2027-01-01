# Muscle Lab

The Godot project: the game, the test range and the menus around them. What the demons are and how they were made is in the [main README](../README.md).

| To | Run |
|---|---|
| Play | `../play.cmd`, or `run.ps1` |
| Open the editor | `run.ps1 -Editor` |
| Run the tests | `test_runner.ps1 -TestAll` |
| Build Windows and Linux archives into `build/` | `build.ps1` |
| Cut a release on GitHub | `release.ps1 -Bump minor` ([docs/release.md](docs/release.md)) |

The menus, settings, sessions, tests and build scripts come from the [Godot multiplayer template](https://github.com/afaucher/Godot-multiplayer-template). The game sits behind them in `scripts/game/demons/mode.gd` ([how that works](docs/game-mode-contract.md)). Playing together is switched off (`features/multiplayer` in `project.godot`) until the demons can be shown on other machines.
