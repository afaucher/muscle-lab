# Learning on the graphics card

A body learns a movement by trying it thousands of times at once, on its own muscles. Nobody draws the movement.

- `card.py`: thousands of copies of one body in MuJoCo Warp. The controller says where the joints should be, 50 times a second; every muscle then pulls by reflex if it is longer than it would be in that pose, or is being stretched. Nothing in it is about one body in particular.
- `getup.py run <body folder> <out folder> <hours>`: teaches it to get up from any fall. A lift holds it up at first and gets weaker each time it succeeds. While a game is open the training stops and frees the card; afterwards it goes on where it was. Godot run with `--headless` does not count as a game.
- `getup.py try <body folder> <out folder> <falls>`: the result in the ordinary physics, on the processor, with no lift. This is the number that counts.

It needs `mujoco-warp` and `warp-lang` (both Apache-2.0), in an environment of their own beside the project's `mujoco` and `numpy`. Not in the game yet.
