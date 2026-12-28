# Report card

One test for every movement, the same each time, run with the body and the decisions that are in the game.

    godot --path godot --headless res://grade.tscn -- grade 16 grades

16 is the number of tries for each. Add ids at the end to grade only some: `grade 16 grades up,crawl`. Without a folder (`-`) it only prints.

| Grade | Works |
|---|---|
| A | 90% or more |
| B | 75% |
| C | 55% |
| D | 30% |
| F | less |

- `grades.json`: the latest full card. `history.jsonl`: one line for every card ever run, so a drop shows.
- `notes.json`: what goes wrong and what is being done about it, in words.

How it is used:

1. Grade before a change to the body, the controller or the decisions, and after it.
2. A change that lowers a grade does not go in, unless the reason is written in `notes.json`.
3. The worst grade that matters most in play is worked on next.
4. With 16 tries, two or three more or fewer is luck. Use 60 to settle a close call.
