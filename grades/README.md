# Report card

One test for every movement, the same each time, run with the body and the decisions that are in the game.

    godot --path godot --headless res://bench/grade.tscn -- grade 16 grades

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

## When something is stuck

Standard procedure: **look at the failures before giving it more practice.**

1. Read the "How they fail, lately" lines in `coach/status.txt` (every trainer writes them), or `WHY=1` with the report card.
2. If most of them happen at one moment, that moment is the job, and it is usually not the thing being practised. Two examples: running never failed while running, it failed at the stop, because the controller braked to a dead halt from a run; the limp on one quadriceps never fails when he starts out hurt, only when the shot lands in mid-stride.
3. Build a short course that is nothing but that moment and try fixes there (minutes, not hours). Then put the fix in the controller and let practice polish it.
4. Two slices without a gain is stuck.

## The plan, checked line by line

`audit.txt` is the printout of two checks. Both put the demon in each situation and print what it did; a line that fails starts with `NO`.

- `godot --headless --path godot res://bench/audit.tscn -- test audit`: the shooting range, three demons side by side, and the abilities worked out from the muscles left.
- `godot --headless --path godot res://bench/audit_tree.tscn -- tree`: every branch of the behaviour tree, from dead to screaming.
