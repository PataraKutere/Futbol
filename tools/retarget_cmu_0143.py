import re,numpy as np
from scipy.spatial.transform import Rotation as R
from pathlib import Path
def read(path):
 a,b=Path(path).read_text().split("MOTION",1)
 tokens=re.findall(r'[^\s{}]+|[{}]',a); i=0;joints=[]
 def joint(parent):
  nonlocal i
  kind=tokens[i];name=tokens[i+1];i+=2; assert tokens[i]=='{';i+=1
  idx=len(joints);row={'name':name,'parent':parent,'offset':np.zeros(3),'channels':[]};joints.append(row)
  while tokens[i]!='}':
   t=tokens[i]
   if t=='OFFSET':row['offset']=np.array([float(x) for x in tokens[i+1:i+4]]);i+=4
   elif t=='CHANNELS':n=int(tokens[i+1]);row['channels']=tokens[i+2:i+2+n];i+=2+n
   elif t=='JOINT':joint(idx)
   elif t=='End':
    i+=3; assert tokens[i]=='OFFSET';i+=5
   else:raise ValueError(t)
  i+=1
 i=1;joint(-1)
 lines=b.strip().splitlines();fps=1/float(lines[1].split(':')[1]);v=np.loadtxt(lines[2:]);n=len(v);poses=[];mats=[];col=0
 for row in joints:
  local=np.zeros((n,3));rot=[];seq=''
  for ch in row['channels']:
   if ch.endswith('position'):local[:, 'XYZ'.index(ch[0])]=v[:,col]
   else:rot.append(v[:,col]);seq+=ch[0]
   col+=1
  mat=R.from_euler(seq,np.stack(rot,axis=-1),degrees=True).as_matrix() if rot else np.tile(np.eye(3),(n,1,1))
  p=row['parent'];off=local+row['offset']
  if p<0:poses.append(off);mats.append(mat)
  else:poses.append(poses[p]+np.einsum('nij,nj->ni',mats[p],off));mats.append(mats[p]@mat)
 return fps,{j['name']:poses[k] for k,j in enumerate(joints)}
def unit(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
def localize(p):
 center=(p['lfemur']+p['rfemur'])/2
 x=p['rfemur']-p['lfemur'];x[:,1]=0;x=unit(x)
 y=np.tile([0,1,0],(len(x),1));z=np.cross(x,y)
 mat=np.stack([x,y,z],axis=1)
 scale=.43/np.median(np.linalg.norm(p['ltibia']-p['lfemur'],axis=1))
 return {k:np.einsum('nij,nj->ni',mat,v-center)*scale for k,v in p.items()},scale
# CMU Graphics Lab data, foot-lock cleaned derivative by EntVista.
# Converter samples actual BVH hierarchical joint positions and computes
# orientation for the project's down-axis 14-bone rig. No synthetic keyframes.
import argparse, hashlib, json
from scipy.signal import find_peaks

ORDER = ["torso","thigh_L","shin_L","foot_L","upper_L","lower_L",
         "thigh_R","shin_R","foot_R","upper_R","lower_R"]
DOWN=np.array([0.,-1.,0.])
RIGHT=np.array([1.,0.,0.])
def safe_unit(v,fallback):
 n=np.linalg.norm(v)
 return v/n if n>1e-8 else fallback.copy()
def aimed_down(v):
 u=safe_unit(v,DOWN)
 # Minimum-twist orientation from the target bone's down axis.
 cross=np.cross(DOWN,u); c=np.clip(np.dot(DOWN,u),-1,1); sn=np.linalg.norm(cross)
 return R.from_rotvec(cross/sn*np.arctan2(sn,c)).as_matrix() if sn>1e-8 else (R.from_rotvec(RIGHT*np.pi).as_matrix() if c<0 else np.eye(3))
def leg_basis(direction,right_hint):
 y=-safe_unit(direction,DOWN)
 x=safe_unit(right_hint-y*np.dot(right_hint,y),RIGHT)
 if abs(np.dot(x,y))>.99: x=safe_unit(np.cross(y,[0.,0.,1.]),RIGHT)
 z=safe_unit(np.cross(x,y),np.array([0.,0.,1.]))
 x=np.cross(y,z)
 return np.stack([x,y,z],axis=1)
def frame_pose(q,i):
 def v(name):return q[name][i]
 hip=(v("lfemur")+v("rfemur"))*.5
 sh=(v("lhumerus")+v("rhumerus"))*.5
 y=safe_unit(sh-hip,np.array([0.,1.,0.]))
 xr=v("rhumerus")-v("lhumerus")
 x=safe_unit(xr-y*np.dot(xr,y),RIGHT)
 z=safe_unit(np.cross(x,y),np.array([0.,0.,1.]))
 torso=np.stack([np.cross(y,z),y,z],axis=1)
 result=[torso]
 for side in ('l','r'):
  thigh=v(side+'tibia')-v(side+'femur')
  shin=v(side+'foot')-v(side+'tibia')
  hint=np.cross(thigh,shin)
  if np.linalg.norm(hint)<.002:hint=RIGHT.copy()
  if np.dot(hint,RIGHT)<0:hint=-hint
  hint=safe_unit(hint,RIGHT)
  a=leg_basis(thigh,hint);b=leg_basis(shin,hint)
  fwd=safe_unit(v(side+'toes')-v(side+'foot'),np.array([0.,0.,-1.]))
  fz=-fwd
  fx=safe_unit(hint-fz*np.dot(hint,fz),RIGHT)
  fy=safe_unit(np.cross(fz,fx),np.array([0.,1.,0.]))
  fx=np.cross(fy,fz)
  foot=np.stack([fx,fy,fz],axis=1)
  arm=aimed_down(torso.T@(v(side+'radius')-v(side+'humerus')))
  fore=aimed_down(arm.T@torso.T@(v(side+'wrist')-v(side+'radius')))
  result.extend([a,a.T@b,b.T@foot,arm,fore])
 return R.from_matrix(np.stack(result)).as_quat()
def samples(q,start,end,count):
 indices=np.rint(np.linspace(start,end,count)).astype(int)
 rows=[]
 prev=None
 for i in indices:
  v=frame_pose(q,i)
  if prev is not None:
   v=np.where(np.sum(v*prev,axis=1,keepdims=True)<0,-v,v)
  prev=v
  rows.append([float(round(x,5)) for x in v.flatten()])
 return rows
def info(path,fps,p):
 return {"file":path.name,"source_sha256":hashlib.sha256(path.read_bytes()).hexdigest(),
         "source_frames":len(p["root"]),"source_fps":round(fps,3)}
def main():
 ap=argparse.ArgumentParser();ap.add_argument("source_dir",type=Path);ap.add_argument("output",type=Path);ap.add_argument("manifest",type=Path);a=ap.parse_args()
 clips={};manifest={}
 for trial in ("10_01","10_02","10_03"):
  path=next(a.source_dir.glob(trial+"__*.bvh"));fps,p=read(path);q,_=localize(p)
  # Identify strongest forward boot swing relative to pelvis. BVH does
  # not contain the ball; this is a swing-phase proxy, not measured ball contact.
  speeds={s:-np.gradient(q[s+"foot"][:,2])*fps for s in "lr"}
  side=max(speeds,key=lambda s:np.max(speeds[s]));assert side=="r", (trial,side)
  peak=int(np.argmax(speeds[side]));strike=peak+2
  start=max(0,strike-round(fps*.18));end=min(len(p["root"])-1,strike+round(fps*.36))
  clips[trial]={"wind":samples(q,start,strike,12),"follow":samples(q,strike,end,20)}
  manifest[trial]={**info(path,fps,p),"side":"R","peak_forward_speed_frame":peak,"peak_forward_relative_mps":round(float(speeds[side][peak]),3),"strike_proxy_frame":strike,"window_start":start,"window_end":end,"note":"phase proxy only; actual in-game contact remains the existing timed kick + IK"}
 for name,trial,start,end in [("run","111_24",334,453),("walk","82_08",1218,1381)]:
  path=next(a.source_dir.glob(trial+"__*.bvh"));fps,p=read(path);q,_=localize(p)
  data=samples(q,start,end,32)
  # Endpoint on the same left-foot forward phase, blended to exact loop seam.
  data[-1]=data[0].copy()
  clips[name]={"cycle":data}
  manifest[name]={**info(path,fps,p),"window_start":start,"window_end":end,"note":"true captured upper-body gait only; lower feet retain physics-stride IK"}
 # GDScript constants are shared once across the 22 athletes.
 text="# Auto-generated by tools/retarget_cmu_0143.py; see assets/cmu_motion_source.json.\nextends RefCounted\nconst JOINT_COUNT:=11\nconst ORDER:="+json.dumps(ORDER,separators=(",",":"))+"\nconst CLIPS:={\n"
 def gdnum(x):return f"{x:.5f}" if x!=0 else "0.0"
 for name,clip in clips.items():
  text+='\t"'+name+'":{\n'
  for phase,rows in clip.items():
   text+='\t\t"'+phase+'":[\n'
   text+= ''.join("\t\t\t["+",".join(gdnum(x) for x in row)+"],\n" for row in rows)
   text+='\t\t],\n'
  text+='\t},\n'
 text+="}\n";a.output.write_text(text)
 a.manifest.write_text(json.dumps({"schema":1,"origin":"CMU Graphics Lab Motion Capture Database","mirror":"https://huggingface.co/datasets/EntVista/metrixel-cmu-mocap-clean","mirror_revision":"6fb1a0e673f023f44684fd53aeb695e492aa36d5","acknowledgment":"The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.","terms":"Free project use including commercial products; no resale of motion data even converted. EntVista processing under original terms.","order":ORDER,"clips":manifest,"generated_sha256":hashlib.sha256(text.encode()).hexdigest()},indent=2)+"\n")
 print(json.dumps(manifest,indent=2))
if __name__=="__main__":main()
