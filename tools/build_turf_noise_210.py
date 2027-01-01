"""Generate original seamless RGBA value/gradient texture; no external art.
Usage: python tools/build_turf_noise_210.py assets/turf_noise_210.png
Only Python standard library, deterministic PNG.
"""
import math,random,struct,sys,zlib
from pathlib import Path
rng=random.Random(210)
N,S=32,256
lattice=[[rng.random() for _ in range(N)] for _ in range(N)]
moisture=[[rng.random() for _ in range(8)] for _ in range(8)]
raw=bytearray()
for y in range(S):
    raw.append(0)
    for x in range(S):
        u=(x+.5)*N/S;v=(y+.5)*N/S
        i=int(u);j=int(v);f=u-i;g=v-j
        fu=f*f*(3-2*f);gu=g*g*(3-2*g);df=6*f*(1-f);dg=6*g*(1-g)
        a=lattice[j%N][i%N];b=lattice[j%N][(i+1)%N];c=lattice[(j+1)%N][i%N];d=lattice[(j+1)%N][(i+1)%N]
        lower=a+(b-a)*fu;upper=c+(d-c)*fu
        val=lower+(upper-lower)*gu
        dx=((b-a)*(1-gu)+(d-c)*gu)*df
        dy=((c-a)*(1-fu)+(d-b)*fu)*dg
        # Periodic, independently seeded wider irrigation/wear mottles.
        mu=(x+.5)*8/S;mv=(y+.5)*8/S
        mi=int(mu);mj=int(mv);mf=mu-mi;mg=mv-mj
        mf=mf*mf*(3-2*mf);mg=mg*mg*(3-2*mg)
        ml=moisture[mj%8][mi%8]*(1-mf)+moisture[mj%8][(mi+1)%8]*mf
        mh=moisture[(mj+1)%8][mi%8]*(1-mf)+moisture[(mj+1)%8][(mi+1)%8]*mf
        raw.extend((round(val*255),round(max(0,min(1,.5+dx/3))*255),round(max(0,min(1,.5+dy/3))*255),round((ml*(1-mg)+mh*mg)*255)))
def chunk(kind,data):
    return struct.pack(">I",len(data))+kind+data+struct.pack(">I",zlib.crc32(kind+data)&0xffffffff)
png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack(">IIBBBBB",S,S,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(raw,9))+chunk(b'IEND',b'')
Path(sys.argv[1]).write_bytes(png)
