import trials; from trials import *
for F in (60,100,150,200,250): run(f"front {F} N",3,push=(.5,.65,"torso",(0,F,0)))
for F in (100,200,300): run(f"behind {F} N",3,push=(.5,.65,"torso",(0,-F,0)))
for F in (100,200,300): run(f"side {F} N",3,push=(.5,.65,"torso",(F,0,0)))
