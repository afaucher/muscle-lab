"""Watch the muscles pull the body through every pose in MuJoCo's own window.
   python live.py            normal
   python live.py --kg 2     2 kg in each hand
In the window: drag to orbit, double-click a body part then Ctrl+drag to shove it."""
import argparse, time, mujoco.viewer
from muscle_pose import *
a=argparse.ArgumentParser(); a.add_argument("--kg",type=float,default=0); kg=a.parse_args().kg
m=build(kg); c=MusclePose(m,kp=120); prev=target(c,{}); c.d.qpos[:]=c.full(prev)[0]; T=.9
poses=[p for p in POSES if not kg or p[0] not in("Bend and twist","High kick")]
with mujoco.viewer.launch_passive(m,c.d) as v:
    v.opt.flags[mujoco.mjtVisFlag.mjVIS_TENDON]=1
    while v.is_running():
        for name,p in poses:
            qt=target(c,p); print(name)
            for k in range(round(2.4/c.dt)):
                if not v.is_running(): break
                t0=time.time(); x=min(1,k*c.dt/T); s=x**3*(10-15*x+6*x*x)
                c.tick(prev+(qt-prev)*s,(qt-prev)*(30*x**2-60*x**3+30*x**4)/T,(qt-prev)*(60*x-180*x**2+120*x**3)/T**2)
                v.sync(); time.sleep(max(0,c.dt-(time.time()-t0)))
            prev=qt
