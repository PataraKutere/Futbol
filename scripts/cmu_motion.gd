extends RefCounted
## Shared retargeted CMU mocap samples, no per-player decode or root motion.
const Data=preload("res://scripts/cmu_motion_data.gd")
const Extra=preload("res://scripts/cmu_motion_extra_data.gd")
const RIGHT_KICK_A:="10_01"
const RIGHT_KICK_B:="10_02"
const RIGHT_KICK_C:="10_03"
const RIGHT_KICK_D:="10_05"

# Recorded source quaternions never change. Decode/normalize each immutable
# joint frame once, lazily per clip/segment; all 22 players share the same
# finite cache. Interpolation and reflection remain bit-for-bit unchanged.
static var normalized_segments:Dictionary={}

static func decoded_frames(clip:String,segment:String)->Array[Quaternion]:
	var bank:Dictionary=Data.CLIPS if Data.CLIPS.has(clip) else Extra.CLIPS
	if not bank.has(clip) or not bank[clip].has(segment): return []
	var frames:Array=bank[clip][segment]
	var result:Array[Quaternion]=[]
	result.resize(frames.size()*Data.JOINT_COUNT)
	for a in frames.size():
		var frame:Array=frames[a]
		for joint in Data.JOINT_COUNT:
			var i:=joint*4
			result[a*Data.JOINT_COUNT+joint]=Quaternion(frame[i],frame[i+1],frame[i+2],frame[i+3]).normalized()
	result.make_read_only()
	if not normalized_segments.has(clip): normalized_segments[clip]={}
	normalized_segments[clip][segment]=result
	return result

static func sample(clip:String,segment:String,phase:float,joint:int,mirror:bool=false)->Quaternion:
	if joint<0 or joint>=Data.JOINT_COUNT: return Quaternion.IDENTITY
	var frames:Array[Quaternion]
	var segments:Variant=normalized_segments.get(clip)
	if segments!=null and segments.has(segment):
		frames=segments[segment]
	else:
		frames=decoded_frames(clip,segment)
	if frames.is_empty(): return Quaternion.IDENTITY
	var last:=frames.size()/Data.JOINT_COUNT-1
	var t:=clampf(phase,0.0,1.0)*float(last)
	var a:=floori(t)
	var b:=mini(a+1,last)
	var index:=joint
	if mirror and joint>0: index=joint+5 if joint<=5 else joint-5
	var q0:=frames[a*Data.JOINT_COUNT+index]
	var q1:=frames[b*Data.JOINT_COUNT+index]
	var q:=q0.slerp(q1,t-float(a)).normalized()
	# Reflection across the athlete's sagittal plane, swapping sides.
	if mirror: q=Quaternion(q.x,-q.y,-q.z,q.w)
	return q

static func blend_pose(existing:Vector3,target:Quaternion,weight:float)->Vector3:
	return Quaternion.from_euler(existing).slerp(target,clampf(weight,0.0,1.0)).normalized().get_euler()
