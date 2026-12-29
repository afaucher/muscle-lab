from run import *; from film import Film
for n in sys.argv[1].split(","):
    B=make(n); print({k:(float(a) if a is not None else None,float(b) if b is not None else None) for k,(a,b) in B.err.items()}); F=Film(B,n); F.shot(); F.save("/home/claude/godot/game/creatures")
