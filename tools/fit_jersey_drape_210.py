"""EDO original loose jersey front panel, fitted to the existing CC0 rig.

Usage: python tools/fit_jersey_drape_210.py input.glb output.glb
No external sources or dependencies. Positions and normals only on the shirt's
front interior; preserve every cross-material seam, bind, weight, index, UV,
and the rest of the body. Use the prior sculpted GLB as input.
"""
import hashlib
import json
import math
import struct
import sys
from collections import defaultdict
from pathlib import Path

def smooth(a,b,x):
    t=max(0.0,min(1.0,(x-a)/(b-a)))
    return t*t*(3-2*t)

def norm(v):
    l=math.sqrt(sum(a*a for a in v))
    return tuple(a/max(l,1e-12) for a in v)
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def add(a,b):return tuple(x+y for x,y in zip(a,b))
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def mul(a,b):return tuple(x*b for x in a)
def key(p):return tuple(round(x,5) for x in p)

def basis(p):
    x,y,_=p
    # Scaled axes keep polynomial fit well-conditioned.
    u=x/0.18
    v=(y-1.24)/0.24
    return (1.0,v,v*v,v*v*v,u*u,u*u*v,u*u*v*v,u*u*u*u)

def solve(rows,targets):
    n=len(rows[0])
    m=[[sum(r[i]*r[j] for r in rows)+(0.001 if i==j else 0.0) for j in range(n)]+[sum(r[i]*z for r,z in zip(rows,targets))] for i in range(n)]
    for i in range(n):
        pivot=max(range(i,n),key=lambda k:abs(m[k][i]))
        m[i],m[pivot]=m[pivot],m[i]
        value=m[i][i]
        assert abs(value)>1e-9
        m[i]=[v/value for v in m[i]]
        for j in range(n):
            if j==i:continue
            f=m[j][i]
            m[j]=[a-f*b for a,b in zip(m[j],m[i])]
    return [r[-1] for r in m]

def main(src,dst):
    raw=Path(src).read_bytes()
    n,typ=struct.unpack_from("<II",raw,12);assert typ==0x4e4f534a
    gltf=json.loads(raw[20:20+n])
    size,typ=struct.unpack_from("<II",raw,20+n);assert typ==0x004e4942
    buf=bytearray(raw[28+n:28+n+size])
    def acc(i):
        a=gltf["accessors"][i];v=gltf["bufferViews"][a["bufferView"]]
        assert a["componentType"]==5126 and a["type"]=="VEC3"
        return a,v.get("byteOffset",0)+a.get("byteOffset",0),v.get("byteStride",12)
    owners=defaultdict(set)
    shirt=None
    for mesh in gltf["meshes"]:
        for p in mesh["primitives"]:
            mat=gltf["materials"][p["material"]]["name"]
            a,o,s=acc(p["attributes"]["POSITION"])
            for i in range(a["count"]):owners[key(struct.unpack_from("<3f",buf,o+i*s))].add(mat)
            if mat=="shirt":shirt=p
    assert shirt is not None
    a,o,s=acc(shirt["attributes"]["POSITION"]);na,no,ns=acc(shirt["attributes"]["NORMAL"])
    vertices=[struct.unpack_from("<3f",buf,o+i*s) for i in range(a["count"])]
    # Exclude sleeve/side/back and join edges. Fit a symmetric broad
    # garment surface; robust refit rejects local nipples/navel outliers.
    chosen=[p for p in vertices if abs(p[0])<0.18 and 1.025<p[1]<1.44 and p[2]<-0.045]
    rows=[basis(p) for p in chosen];targets=[p[2] for p in chosen]
    weights=solve(rows,targets)
    def surface(p):return sum(a*b for a,b in zip(basis(p),weights))
    chosen=[p for p in chosen if abs(surface(p)-p[2])<0.014]
    weights=solve([basis(p) for p in chosen],[p[2] for p in chosen])
    def sculpt(p):
        x,y,z=p
        front=1-smooth(-.085,-.045,z)
        t=smooth(1.00,1.075,y)*(1-smooth(1.395,1.47,y))*(1-smooth(.128,.19,abs(x)))*front
        # Loose cloth bridges small anatomy dents/ridges. A subtle
        # diagonal 2 mm fold remains instead of a plastic flat panel.
        fold=.0014*math.sin(x*31+(y-1.24)*12)
        target=surface(p)-.006+fold
        shift=max(-.022,min(.022,target-z))
        return (x,y,z+shift*t*.96)
    moved=0;peak=0.0;before=[];after=[]
    for i,p in enumerate(vertices):
        q=p if len(owners[key(p)])>1 else sculpt(p)
        delta=math.dist(p,q)
        if delta>1e-7:
            old=struct.unpack_from("<3f",buf,no+i*ns)
            t=norm(cross(old,(0,1,0) if abs(old[1])<.9 else (1,0,0)))
            b=norm(cross(old,t));step=.00025
            dt=sub(sculpt(add(p,mul(t,step))),sculpt(sub(p,mul(t,step))))
            db=sub(sculpt(add(p,mul(b,step))),sculpt(sub(p,mul(b,step))))
            normal=norm(cross(dt,db))
            # The front drape is smooth; avoid retaining the old sharply
            # angled nipple normals after flattening its actual geometry.
            x,y,z=p
            strength=smooth(1.045,1.11,y)*(1-smooth(1.36,1.44,y))*(1-smooth(.12,.18,abs(x)))*(1-smooth(-.09,-.05,z))
            dx=(surface((x+step,y,z))-surface((x-step,y,z)))/(2*step)
            dy=(surface((x,y+step,z))-surface((x,y-step,z)))/(2*step)
            drape_normal=norm((dx,dy,-1))
            normal=norm(tuple(a*(1-strength*.87)+b*strength*.87 for a,b in zip(normal,drape_normal)))
            struct.pack_into("<3f",buf,no+i*ns,*normal)
            struct.pack_into("<3f",buf,o+i*s,*q)
            moved+=1;peak=max(peak,delta)
        if abs(p[0])<.12 and 1.12<p[1]<1.35 and p[2]<-.085:
            before.append(abs(p[2]-surface(p)))
            after.append(abs(q[2]-(surface(p)-.006)))
    actual=[struct.unpack_from("<3f",buf,o+i*s) for i in range(a["count"])]
    a.update(min=[min(p[k] for p in actual) for k in range(3)],max=[max(p[k] for p in actual) for k in range(3)])
    if "min" in na or "max" in na:
        normals=[struct.unpack_from("<3f",buf,no+i*ns) for i in range(na["count"])]
        na.update(min=[min(p[k] for p in normals) for k in range(3)],max=[max(p[k] for p in normals) for k in range(3)])
    blob=json.dumps(gltf,separators=(",",":")).encode();blob+=b" "*((-len(blob))%4)
    out=struct.pack("<III",0x46546c67,2,12+8+len(blob)+8+len(buf))+struct.pack("<II",len(blob),0x4e4f534a)+blob+struct.pack("<II",len(buf),0x004e4942)+buf
    Path(dst).write_bytes(out)
    print(json.dumps({"base_sha256":hashlib.sha256(raw).hexdigest(),"refined_sha256":hashlib.sha256(out).hexdigest(),"shirt_vertices":moved,"maximum_displacement_m":peak,"front_panel_deviation_before_m":sum(before)/len(before),"front_panel_deviation_after_m":sum(after)/len(after),"panel_samples":len(before)},indent=2))
if __name__=="__main__":main(*sys.argv[1:])
