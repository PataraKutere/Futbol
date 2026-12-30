extends RefCounted
## Shared retargeted CMU mocap samples, no per-player decode or root motion.
const Data=preload("res://scripts/cmu_motion_data.gd")
const Extra=preload("res://scripts/cmu_motion_extra_data.gd")
const RIGHT_KICK_A:="10_01"
const RIGHT_KICK_B:="10_02"
const RIGHT_KICK_C:="10_03"
const RIGHT_KICK_D:="10_05"

static func sample(clip:String,segment:String,phase:float,joint:int,mirror:bool=false)->Quaternion:
	var bank:Dictionary=Data.CLIPS if Data.CLIPS.has(clip) else Extra.CLIPS
	if not bank.has(clip) or not bank[clip].has(segment) or joint<0 or joint>=Data.JOINT_COUNT: return Quaternion.IDENTITY
	var frames:Array=bank[clip][segment]
	var t:=clampf(phase,0.0,1.0)*float(frames.size()-1)
	var a:=floori(t)
	var b:=mini(a+1,frames.size()-1)
	var index:=joint
	if mirror and joint>0: index=joint+5 if joint<=5 else joint-5
	var i:=index*4
	var q0:=Quaternion(frames[a][i],frames[a][i+1],frames[a][i+2],frames[a][i+3]).normalized()
	var q1:=Quaternion(frames[b][i],frames[b][i+1],frames[b][i+2],frames[b][i+3]).normalized()
	var q:=q0.slerp(q1,t-float(a)).normalized()
	# Reflection across the athlete's sagittal plane, swapping sides.
	if mirror: q=Quaternion(q.x,-q.y,-q.z,q.w)
	return q

static func blend_pose(existing:Vector3,target:Quaternion,weight:float)->Vector3:
	return Quaternion.from_euler(existing).slerp(target,clampf(weight,0.0,1.0)).normalized().get_euler()
