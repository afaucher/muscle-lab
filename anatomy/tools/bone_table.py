"""python anatomy/tools/bone_table.py <folder with results/>   writes anatomy/bones/bones.json and TABLE.md"""
import sys,json,glob,os
B=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),"bones"); R=[json.load(open(p)) for p in sorted(glob.glob(sys.argv[1]+"/results/*.json"))]
json.dump(R,open(B+"/bones.json","w",newline="\n"),indent=1)
o=["# Every bone","","Written by `anatomy/tools/bone_table.py`. Differences are distances in millimetres between the scan's outer surface and the light mesh, at true scale. *Typical worst* means 95% of the surface is closer than this; *worst* is the largest distance found from either side. Links, checksums and the rest are in `bones.json`.","","| Species | Bone | Specimen | Scan | Light | Faces | Length mm | Typical worst mm | Worst mm | Licence | Notes |","|---|---|---|---|---|---|---|---|---|---|---|"]
for r in R:
    d=r["deviation_mm"]; n=", ".join(x for x in("mirrored from the "+r["scanned_side"] if r["mirrored"] else "","another animal" if r["filled_from_other_animal"] else "") if x)
    o.append(f"| {r['species'].replace('_',' ')} | {r['bone']} | {r['specimen']} | {r['raw_bytes']/1e6:.1f} MB | {r['bytes']/1e3:.0f} KB | {r['faces']} | {r['length_mm']:.0f} | {max(d['p95'],d['back_p95']):.2f} | {max(d['max'],d['back_max']):.2f} | {r['licence']} | {n} |")
open(B+"/TABLE.md","w",encoding="utf8",newline="\n").write("\n".join(o)+"\n")
g=lambda q:[r for r in R if q(r)]
print(len(R),"bones, light total MB",round(sum(r["bytes"] for r in R)/1e6,2),"scan GB",round(sum(r["raw_bytes"] for r in R)/1e9,2))
for nm,q in(("skulls",lambda r:r["bone"] in("cranium","mandible")),("others",lambda r:r["bone"] not in("cranium","mandible"))):
    x=g(q); p=[max(r["deviation_mm"]["p95"],r["deviation_mm"]["back_p95"]) for r in x]; w=[(max(r["deviation_mm"]["max"],r["deviation_mm"]["back_max"]),r["species"],r["bone"]) for r in x]; print(nm,"typical worst",min(p),max(p),"worst",sorted(w)[-3:],"faces/human",min(r["faces"]/r["human_faces"] for r in x),max(r["faces"]/r["human_faces"] for r in x))
print("volume<=0",[r["bone"] for r in R if r["volume_cm3"]<=0],"closed",sum(r["open_edges"]==0 for r in R),"turned",sorted([(r["turned_edges"],r["species"],r["bone"]) for r in R])[-6:])
