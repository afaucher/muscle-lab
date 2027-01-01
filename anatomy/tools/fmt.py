"""Reading and writing species files. The format is described in ../FORMAT.md."""
import json,os
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def load(name):
    p=name if name.endswith(".json") else os.path.join(ROOT,"species",name,"species.json")
    return json.load(open(p,encoding="utf-8")),os.path.dirname(os.path.abspath(p))
def sources(): return json.load(open(os.path.join(ROOT,"sources.json"),encoding="utf-8"))["sources"]
def val(x): return x["v"] if isinstance(x,dict) and "v" in x else x
def save(d,path):
    """One line per bone, joint or muscle, so a change shows up as one changed line."""
    j=lambda x: json.dumps(x,ensure_ascii=False,separators=(", ",": "))
    out=[]
    for k,v in d.items():
        if isinstance(v,list) and v and isinstance(v[0],dict): out.append(j(k)+": [\n  "+",\n  ".join(j(e) for e in v)+"\n ]")
        else: out.append(j(k)+": "+j(v))
    open(path,"w",encoding="utf-8",newline="\n").write("{\n "+",\n ".join(out)+"\n}\n")
