# Keeping the muscles from showing through each other

Neighbouring muscles used to swap places as he moved: about 10% of the skin popped in and out during a walk. Now about 1.6%.

* `fix.py <data in> <data out>`: flesh that lies together follows the bones together (weights are blended with touching neighbours); what is covered lies a millimetre below what covers it; the belly's sheets get a real thickness. `GAP=.0012 LIM=.002` made the current files.
* `share.py <data>`: writes `muscle_out.bin` (which way is out of the limb, so swelling never pushes inward) and who touches whom (`w` in demon.json, so neighbours swell and sway together).
* `run.py`, `ride.py`, `who.py`: the measurements. Run them again after touching the anatomy.
* `game/flicker.tscn -- flicker <dir>`: pictures of a walk from close up.
