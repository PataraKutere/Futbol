"""Original sculpted relief pass for the existing CC0 weighted athlete GLB.

Run on the legacy base exported by build_athlete.py:
    python tools/refine_athlete_glb.py base.glb athlete.glb
No dependencies. Preserve mesh topology, UVs, skin weights and bind transforms.
"""
import hashlib
import json
import math
import struct
import sys
from pathlib import Path

def smooth(a,b,x):
    t=max(0,min(1,(x-a)/(b-a)))
    return t*t*(3-2*t)

def envelope(x,lo,hi,w):
    return smooth(lo,lo+w,x)*(1-smooth(hi-w,hi,x))

def gauss(x,s):
    return math.exp(-(x/s)**2)

def add(a,b): return tuple(x+y for x,y in zip(a,b))
def sub(a,b): return tuple(x-y for x,y in zip(a,b))
def mul(v,a): return tuple(x*a for x in v)
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(v): return mul(v,1/max(math.sqrt(sum(x*x for x in v)),1e-9))

def sculpt(p,material):
    x,y,z=p
    if material=="shirt":
        # Loose jersey across ribcage, oblique tension folds and tucked hem.
        # Zero displacement at neck/sleeve joins and waistband to avoid cracks.
        torso=envelope(y,.96,1.49,.07)*(1-smooth(.165,.215,abs(x)))
        panel=smooth(.025,.085,abs(z))
        drape=(.003+.0045*gauss(y-1.14,.16)+.0035*math.sin(x*35+y*11))*torso*panel
        chest=gauss(y-1.33,.095)*torso
        shoulder=(smooth(.08,.17,abs(x))*(1-smooth(.185,.23,abs(x))))*envelope(y,1.29,1.49,.045)
        return (x*(1+.045*torso+.035*shoulder),y+.003*shoulder,z+math.copysign(drape+.007*chest*panel,z))
    if material=="shorts":
        # Flared leg openings, fabric draping rather than painted thighs.
        seam=envelope(y,.68,.96,.038)
        local_x=x-math.copysign(.095,x)
        fullness=.012*seam*(.75+.25*math.cos((y-.68)*24))
        return (x+local_x*.15*seam*smooth(.008,.040,abs(x)),y,z+math.copysign(fullness*smooth(.012,.048,abs(z)),z))
    if material=="socks":
        # Sports socks retain anatomical calf volume with a sculpted cuff.
        seam=envelope(y,.11,.36,.015)
        cuff=gauss(y-.336,.012)*seam
        local_x=x-math.copysign(.095,x)
        return (x+local_x*(.055*seam+.105*cuff),y,z*(1+.03*seam+.07*cuff))
    if material=="skin":
        # Existing anatomical face gains restrained actual surface relief.
        # Keep scalp and deforming neck entirely untouched.
        f=envelope(y,1.53,1.70,.025)*(1-smooth(-.105,-.035,z))
        eye=gauss(abs(x)-.031,.015)*gauss(y-1.666,.009)
        brow=gauss(abs(x)-.032,.021)*gauss(y-1.681,.007)
        cheek=gauss(abs(x)-.043,.023)*gauss(y-1.635,.022)
        chin=gauss(x,.037)*gauss(y-1.557,.015)
        return (x,y,z+f*(.0038*eye-.0032*brow-.0037*cheek-.0026*chin))
    # Foot contact geometry is unchanged.
    return p

def main(src,dst):
    raw=Path(src).read_bytes()
    n,kind=struct.unpack_from("<II",raw,12)
    assert kind==0x4e4f534a
    g=json.loads(raw[20:20+n])
    size,kind=struct.unpack_from("<II",raw,20+n)
    assert kind==0x004e4942
    data=bytearray(raw[28+n:28+n+size])
    def get_acc(i):
        a=g["accessors"][i]; view=g["bufferViews"][a["bufferView"]]
        assert a["componentType"]==5126 and a["type"]=="VEC3"
        start=view.get("byteOffset",0)+a.get("byteOffset",0)
        stride=view.get("byteStride",12)
        return a, start, stride
    # glTF splits the same geometric vertex into each adjacent material.
    # Freeze shared positions before sculpting so no cuff/neck/hem cracks.
    from collections import defaultdict
    owners=defaultdict(set)
    def vertex_key(p): return tuple(round(x,5) for x in p)
    for mesh in g["meshes"]:
        for primitive in mesh["primitives"]:
            mat=g["materials"][primitive["material"]]["name"]
            pa,p0,ps=get_acc(primitive["attributes"]["POSITION"])
            for i in range(pa["count"]):
                owners[vertex_key(struct.unpack_from("<3f",data,p0+i*ps))].add(mat)
    boundaries={p for p,mats in owners.items() if len(mats)>1}
    report={}
    for mesh in g["meshes"]:
        for primitive in mesh["primitives"]:
            mat=g["materials"][primitive["material"]]["name"]
            pa,p0,ps=get_acc(primitive["attributes"]["POSITION"])
            na,n0,ns=get_acc(primitive["attributes"]["NORMAL"])
            assert pa["count"]==na["count"]
            pmin=[math.inf]*3;pmax=[-math.inf]*3; peak=0; moved=0
            for i in range(pa["count"]):
                p=struct.unpack_from("<3f",data,p0+i*ps)
                old=struct.unpack_from("<3f",data,n0+i*ns)
                q=p if vertex_key(p) in boundaries else sculpt(p,mat)
                diff=math.dist(p,q)
                if diff>1e-7:
                    t=norm(cross(old,(0,1,0) if abs(old[1])<.9 else (1,0,0)))
                    b=norm(cross(old,t))
                    step=.00025
                    tangent=sub(sculpt(add(p,mul(t,step)),mat),sculpt(sub(p,mul(t,step)),mat))
                    bitangent=sub(sculpt(add(p,mul(b,step)),mat),sculpt(sub(p,mul(b,step)),mat))
                    normal=norm(cross(tangent,bitangent))
                    struct.pack_into("<3f",data,n0+i*ns,*normal)
                    struct.pack_into("<3f",data,p0+i*ps,*q)
                    moved+=1
                    peak=max(peak,diff)
                for k in range(3): pmin[k]=min(pmin[k],q[k]);pmax[k]=max(pmax[k],q[k])
            pa.update(min=pmin,max=pmax)
            # Existing file's NORMAL min/max, if present, must match updated data.
            if "min" in na or "max" in na:
                values=[struct.unpack_from("<3f",data,n0+i*ns) for i in range(na["count"])]
                na.update(min=[min(v[k] for v in values) for k in range(3)],max=[max(v[k] for v in values) for k in range(3)])
            report[mat]={"moved":moved,"max_displacement_m":peak}
    blob=json.dumps(g,separators=(",",":")).encode()
    blob+=b" "*((-len(blob))%4)
    data+=b"\0"*((-len(data))%4)
    out=struct.pack("<III",0x46546c67,2,12+8+len(blob)+8+len(data))+struct.pack("<II",len(blob),0x4e4f534a)+blob+struct.pack("<II",len(data),0x004e4942)+data
    Path(dst).write_bytes(out)
    print(json.dumps({"base_sha256":hashlib.sha256(raw).hexdigest(),"refined_sha256":hashlib.sha256(out).hexdigest(),"surfaces":report},indent=2))
if __name__=="__main__":
    main(*sys.argv[1:])
