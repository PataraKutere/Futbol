"""Validate against the unmodified CC0 base file supplied from prior commit."""
import collections,json,math,struct,sys
from pathlib import Path

def load(path):
    raw=Path(path).read_bytes(); size=struct.unpack_from("<I",raw,12)[0]
    return json.loads(raw[20:20+size]),raw[28+size:]
g0,d0=load(sys.argv[1]);g1,d1=load(sys.argv[2])
def acc(g,d,index):
    a=g["accessors"][index]; v=g["bufferViews"][a["bufferView"]]
    fmt={5121:"B",5123:"H",5125:"I",5126:"f"}[a["componentType"]]
    count={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]
    fmt="<"+fmt*count
    size=struct.calcsize(fmt)
    start=v.get("byteOffset",0)+a.get("byteOffset",0)
    return [struct.unpack_from(fmt,d,start+i*v.get("byteStride",size)) for i in range(a["count"])]
assert g0["skins"]==g1["skins"] and g0["nodes"]==g1["nodes"]
for skin in g0["skins"]:
    i=skin["inverseBindMatrices"]; assert acc(g0,d0,i)==acc(g1,d1,i)
seams=collections.defaultdict(list)
triangles=0
for a,b in zip(g0["meshes"][0]["primitives"],g1["meshes"][0]["primitives"]):
    mat=g0["materials"][a["material"]]["name"]
    assert a==b
    old=acc(g0,d0,a["attributes"]["POSITION"])
    new=acc(g1,d1,b["attributes"]["POSITION"])
    ns=acc(g1,d1,b["attributes"]["NORMAL"])
    assert len(old)==len(new)==len(ns)
    assert all(abs(math.sqrt(sum(x*x for x in n))-1)<0.01 for n in ns)
    for attr in ["JOINTS_0","WEIGHTS_0"]:
        assert acc(g0,d0,a["attributes"][attr])==acc(g1,d1,b["attributes"][attr])
    i=a["indices"]; old_indices=acc(g0,d0,i); assert old_indices==acc(g1,d1,i)
    triangles+=len(old_indices)//3
    if mat=="boots": assert old==new
    for p,q in zip(old,new):
        seams[tuple(round(x,5) for x in p)].append((mat,p,q))
    print(mat,"unchanged indices/weights, max sculpt mm",round(max(math.dist(x,y) for x,y in zip(old,new))*1000,3))
seam_count=0
for entries in seams.values():
    if len({m for m,_,_ in entries})>1:
        seam_count+=1
        assert all(p==q for _,p,q in entries),"cross-material seam moved"
assert triangles==9546
print("ATHLETE_RELIEF topology, skin, bind pose and",seam_count,"cross-material seam positions exactly preserved; triangles",triangles)
