"""Download the open-source work this builds on into prior-art/. Safe to rerun; needs git.
   python fetch_prior_art.py            code only (about 650 MB)
   python fetch_prior_art.py --meshes   also RLMuscle's volumetric muscle meshes (2.8 GB)"""
import subprocess, sys, pathlib, os
R={"myo_sim":"MyoHub/myo_sim","musclemimic":"amathislab/musclemimic","musclemimic_models":"amathislab/musclemimic_models",
   "rlmuscleV2":"chunleili/rlmuscleV2","MASS":"lsw9021/MASS","MS-Human-700":"LNSGroup/MS-Human-700",
   "human-atlas":"ashemag/human-atlas","z-anatomy":"Z-Anatomy/Models-of-human-anatomy"}
d=pathlib.Path(__file__).parent/"prior-art"; d.mkdir(exist_ok=True)
for n,r in R.items():
    if (d/n/".git").exists(): print("have",n); continue
    print("getting",n); subprocess.run(["git","clone","--depth","1",f"https://github.com/{r}",str(d/n)],check=False)
if "--meshes" in sys.argv:
    subprocess.run([sys.executable,"-m","pip","install","-q","huggingface_hub"],check=True)
    subprocess.run([sys.executable,"tools/fetch_assets.py","humanV2"],cwd=d/"rlmuscleV2",check=True)
