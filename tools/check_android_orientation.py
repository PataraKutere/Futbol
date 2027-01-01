#!/usr/bin/env python3
"""Verify Godot 4.8 automatic landscape export uses Android userLandscape (11)."""
import argparse, struct, zipfile
from pathlib import Path

def u16(data,off): return struct.unpack_from("<H",data,off)[0]
def u32(data,off): return struct.unpack_from("<I",data,off)[0]
def size8(data,off):
    first=data[off]
    return (first,off+1) if first<128 else (((first&127)<<8)|data[off+1],off+2)
def size16(data,off):
    first=u16(data,off)
    return (first,off+2) if first<32768 else (((first&32767)<<16)|u16(data,off+2),off+4)
def strings(data,off):
    hdr=u16(data,off+2)
    count=u32(data,off+8); flags=u32(data,off+16); base=off+u32(data,off+20)
    out=[]
    for i in range(count):
        pos=base+u32(data,off+hdr+4*i)
        if flags&0x100:
            _,pos=size8(data,pos)
            n,pos=size8(data,pos)
            out.append(data[pos:pos+n].decode("utf-8"))
        else:
            n,pos=size16(data,pos)
            out.append(data[pos:pos+2*n].decode("utf-16le"))
    return out

def launcher_orientation(data):
    assert u16(data,0)==3,"expected Android binary XML"
    pool=[]; stack=[]; activities={}; launchers=[]
    off=u16(data,2)
    while off<len(data):
        kind,header,n=struct.unpack_from("<HHI",data,off)
        assert n>=header>=8 and off+n<=len(data),"corrupt AXML chunk"
        if kind==1:
            pool=strings(data,off)
        elif kind==0x102:
            ext=off+header
            tag=pool[u32(data,ext+4)]
            start,asize,count=struct.unpack_from("<HHH",data,ext+8)
            attrs={}
            for i in range(count):
                pos=ext+start+i*asize
                name=pool[u32(data,pos+4)]
                raw=u32(data,pos+8); type_id=data[pos+15]; val=u32(data,pos+16)
                attrs[name]=pool[raw] if raw!=0xffffffff else (pool[val] if type_id==3 else val)
            stack.append((tag,attrs))
            if tag=="activity":
                activities[attrs.get("name")]=attrs.get("screenOrientation")
            elif tag=="intent-filter":
                attrs["_main"]=False;attrs["_launcher"]=False
            elif tag in ("action","category") and len(stack)>=2 and stack[-2][0]=="intent-filter":
                par=stack[-2][1]
                if tag=="action" and attrs.get("name")=="android.intent.action.MAIN": par["_main"]=True
                if tag=="category" and attrs.get("name")=="android.intent.category.LAUNCHER": par["_launcher"]=True
        elif kind==0x103:
            tag,attrs=stack.pop()
            if tag=="intent-filter" and attrs.get("_main") and attrs.get("_launcher") and stack:
                parent,pa=stack[-1]
                if parent in ("activity","activity-alias"):
                    launchers.append(pa.get("targetActivity",pa.get("name")))
        off+=n
    assert launchers,"no launcher activity"
    return [(name,activities.get(name)) for name in launchers]

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("apk",type=Path)
    parser.add_argument("--expected",type=int,default=11)
    args=parser.parse_args()
    with zipfile.ZipFile(args.apk) as z: result=launcher_orientation(z.read("AndroidManifest.xml"))
    # Godot SCREEN_SENSOR_LANDSCAPE exports userLandscape, respecting the
    # device's rotation lock. Android's sensorLandscape (6) ignores that lock.
    # https://developer.android.com/guide/topics/manifest/activity-element
    labels={0:"landscape",6:"sensorLandscape",11:"userLandscape"}
    assert all(orientation in (args.expected,labels.get(args.expected)) for _,orientation in result),result
    print("EDO_ANDROID_ORIENTATION",result,"expected",args.expected)
