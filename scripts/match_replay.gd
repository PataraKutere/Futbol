extends Node3D
const StadiumCameraClearance=preload("res://scripts/stadium_camera_clearance.gd")
## Presentation-only match replay. Never writes a live body's transform, velocity,
## clock, score, animation state, RNG or input. The stadium is rendered once.
const SAMPLE_INTERVAL := 1.0/12.0
const CAPACITY := 49 # <=4 seconds of live motion
const LIVE_HIDE_LAYER := 1 << 18
const ALL_3D_LAYERS := (1 << 20)-1
const CLIP_MAX_AGE := 18.0

var ring:Array[Dictionary]=[]
var ring_sources:Array[Node3D]=[]
var ring_rigs:Array[Node3D]=[]
var ring_skeletons:Array[Skeleton3D]=[]
var ring_bone_counts:=PackedInt32Array()
var ring_pose_count:=0
var capture_topology_rebuilds:=0
var clip:Array[Dictionary]=[]
var clip_sources:Array[Node3D]=[]
var clip_rigs:Array[Node3D]=[]
var clip_skeletons:Array[Skeleton3D]=[]
var clip_bone_counts:=PackedInt32Array()
var clip_title:="GOL"
var clip_context:Dictionary={}
const ANGLE_LABELS:Array[String]=["YAN", "KALE", "TAKTİK"]
var angle_index:=0
var clip_clock:=-100.0
var last_sample:=-100.0
var active:=false
var elapsed:=0.0
var playback_duration:=0.0
var paused:=false
const SPEEDS:Array[float]=[1.0,0.5]
var speed_index:=0
var replay_focus:=Vector3.INF
var replay_eye:=Vector3.INF
var ghost_root:Node3D
var ghost_rigs:Array[Node3D]=[]
var ghost_skeletons:Array[Skeleton3D]=[]
var ghost_bone_counts:=PackedInt32Array()
var playback_index:=1
var ghost_ball:Node3D
var replay_camera:Camera3D
var live_camera:Camera3D
var live_layers:Array[Dictionary]=[]
var camera_side:=1.0
var camera_depth_offset:=11.0

func clear_history(clear_clip:bool=false)->void:
	ring.clear()
	ring_sources.clear()
	ring_rigs.clear()
	ring_skeletons.clear()
	ring_bone_counts.clear()
	ring_pose_count=0
	last_sample=-100.0
	if clear_clip:
		clip.clear()
		clip_sources.clear()
		clip_rigs.clear()
		clip_skeletons.clear()
		clip_bone_counts.clear()
		clip_context.clear()
		clip_clock=-100.0

func roster(players:Array,official:Node3D)->Array[Node3D]:
	var result:Array[Node3D]=[]
	for p in players:
		if is_instance_valid(p): result.append(p)
	if is_instance_valid(official): result.append(official)
	return result

func source_matches(p:Node3D,index:int)->bool:
	if index>=ring_sources.size() or ring_sources[index]!=p: return false
	# Rigs/skeletons can be replaced independently of the body. A clip
	# never applies old pose offsets to an incompatible current skin.
	return is_instance_valid(p.rig) and is_instance_valid(p.athlete_skeleton) and ring_rigs[index]==p.rig and ring_skeletons[index]==p.athlete_skeleton and ring_bone_counts[index]==ring_skeletons[index].get_bone_count()

func capture_topology_matches(players:Array,official:Node3D)->bool:
	var index:=0
	for p in players:
		if not is_instance_valid(p): continue
		if not source_matches(p,index): return false
		index+=1
	if is_instance_valid(official):
		if not source_matches(official,index): return false
		index+=1
	return index==ring_sources.size()

func rebuild_capture_topology(players:Array,official:Node3D)->bool:
	clear_history()
	for p in roster(players,official):
		if not is_instance_valid(p.rig) or not is_instance_valid(p.athlete_skeleton):
			clear_history()
			return false
		var skeleton:Skeleton3D=p.athlete_skeleton
		var count:=skeleton.get_bone_count()
		ring_sources.append(p)
		ring_rigs.append(p.rig)
		ring_skeletons.append(skeleton)
		ring_bone_counts.append(count)
		ring_pose_count+=count
	capture_topology_rebuilds+=1
	return true

func capture(clock:float,players:Array,official:Node3D,ball:Node3D,force:bool=false)->void:
	if not is_instance_valid(ball) or not is_instance_valid(ball.shell): return
	if not force and clock>=last_sample and clock-last_sample<SAMPLE_INTERVAL-0.0001: return
	if last_sample>clock+0.001: clear_history(true)
	# The stable accepted roster and exact skeleton layout are reused;
	# there is no new candidate array or repeated property lookup per bone.
	if not capture_topology_matches(players,official):
		if not rebuild_capture_topology(players,official): return
	var transforms:Array[Transform3D]=[]
	transforms.resize(ring_sources.size())
	var rotations:=PackedVector4Array()
	rotations.resize(ring_pose_count)
	var visibility:=PackedByteArray()
	visibility.resize(ring_sources.size())
	var offset:=0
	for i in ring_sources.size():
		var rig:=ring_rigs[i]
		var source:=ring_sources[i]
		if source.has_method("flush_skin_pose"): source.flush_skin_pose()
		transforms[i]=rig.global_transform
		visibility[i]=1 if rig.is_visible_in_tree() else 0
		var skeleton:=ring_skeletons[i]
		for j in ring_bone_counts[i]:
			var q:=skeleton.get_bone_pose_rotation(j)
			# Keep all four original 32-bit values in one packed slot.
			# No quantization, decimation or dropped animated bones.
			rotations[offset]=Vector4(q.x,q.y,q.z,q.w)
			offset+=1
	var frame:Dictionary={"clock":clock,"rigs":transforms,"rotations":rotations,"visible":visibility,"ball":ball.shell.global_transform}
	# A saved shot can be classified in the same physics tick as the last
	# observation; replace rather than fabricate a duplicate timestamp.
	if not ring.is_empty() and absf(float(ring.back().clock)-clock)<0.0001:
		ring[ring.size()-1]=frame
	else:
		ring.append(frame)
		if ring.size()>CAPACITY: ring.pop_front()
	while ring.size()>1 and clock-float(ring[0].clock)>4.0+0.001:
		ring.pop_front()
	last_sample=clock

func mark_event(title:String,clock:float,players:Array,official:Node3D,ball:Node3D,context:Dictionary={})->void:
	capture(clock,players,official,ball,true)
	if ring.size()<2 or clock-float(ring[0].clock)<0.16: return
	# Only one bounded clip, not a growing archive or part of career saves.
	clip=ring.duplicate()
	clip_sources=ring_sources.duplicate()
	clip_rigs=ring_rigs.duplicate()
	clip_skeletons=ring_skeletons.duplicate()
	clip_bone_counts=ring_bone_counts.duplicate()
	clip_title=title
	clip_clock=clock
	# One event context only: no archive or artificial statistics.
	clip_context=context.duplicate(true)

func available(clock:float,at_fulltime:bool=false)->bool:
	if clip.size()<2 or (not at_fulltime and clock-clip_clock>CLIP_MAX_AGE): return false
	for i in clip_sources.size():
		var p:=clip_sources[i]
		if not is_instance_valid(p) or not is_instance_valid(p.rig) or not is_instance_valid(p.athlete_skeleton) or p.rig!=clip_rigs[i] or p.athlete_skeleton!=clip_skeletons[i] or p.athlete_skeleton.get_bone_count()!=clip_bone_counts[i]: return false
	return true

func _hide_geometry(node:Node)->void:
	if node is VisualInstance3D:
		var row:Dictionary={"node":node,"layers":node.layers}
		if node is GeometryInstance3D:
			row["shadow"]=node.cast_shadow
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		live_layers.append(row)
		node.layers=LIVE_HIDE_LAYER
	for child in node.get_children():
		_hide_geometry(child)

func start_playback(clock:float,camera:Camera3D,ball:Node3D,live_nodes:Array,budget:float,at_fulltime:bool=false)->bool:
	if active or not available(clock,at_fulltime) or budget<0.3: return false
	live_camera=camera
	ghost_root=Node3D.new()
	ghost_root.name="ReplayVisuals"
	add_child(ghost_root)
	ghost_rigs.clear()
	ghost_skeletons.clear()
	ghost_bone_counts.clear()
	for p in clip_sources:
		# The duplicate is only the skin/rig tree; no CharacterBody, collision,
		# gameplay script, input or animation process is duplicated.
		var rig:Node3D=p.rig.duplicate(0)
		ghost_root.add_child(rig)
		var skeletons:=rig.find_children("*","Skeleton3D",true,false)
		if skeletons.size()!=1:
			stop_playback()
			return false
		ghost_rigs.append(rig)
		ghost_skeletons.append(skeletons[0])
		ghost_bone_counts.append(skeletons[0].get_bone_count())
	ghost_ball=ball.shell.duplicate(0)
	ghost_root.add_child(ghost_ball)
	# Use a separate camera. Input mapping, restart camera and the original
	# rig world transforms are untouched. Only the replay camera excludes
	# live geometry; layer bits are restored exactly even on skip/exit.
	for node in live_nodes:
		if is_instance_valid(node): _hide_geometry(node)
	replay_camera=Camera3D.new()
	replay_camera.name="ReplayCamera"
	replay_camera.cull_mask=ALL_3D_LAYERS & ~LIVE_HIDE_LAYER
	replay_camera.fov=53.0
	ghost_root.add_child(replay_camera)
	replay_camera.make_current()
	active=true
	angle_index=0
	elapsed=0.0
	paused=false
	speed_index=0
	replay_focus=Vector3.INF
	replay_eye=Vector3.INF
	playback_index=1
	playback_duration=minf(maxf(0.32,float(clip.back().clock)-float(clip[0].clock)),budget)
	var end:Vector3=Transform3D(clip.back().ball).origin
	camera_side=-1.0 if end.x>0 else 1.0
	camera_depth_offset=-11.0 if end.z>0 else 11.0
	_apply_frame(float(clip[0].clock))
	return true

func update_playback(dt:float)->void:
	if not active or paused: return
	elapsed+=maxf(0,dt)*SPEEDS[speed_index]
	if elapsed>=playback_duration:
		stop_playback()
		return
	var sample_clock:=lerpf(float(clip[0].clock),float(clip.back().clock),elapsed/playback_duration)
	_apply_frame(sample_clock,dt)

func toggle_paused()->bool:
	if not active: return false
	paused=not paused
	return true

func cycle_speed()->bool:
	if not active: return false
	speed_index=(speed_index+1)%SPEEDS.size()
	return true

func seek_fraction(fraction:float)->bool:
	if not active or not is_finite(fraction): return false
	elapsed=clampf(fraction,0.0,1.0)*playback_duration
	playback_index=1
	# Seeking sets the presentation pose immediately, retaining exactly the
	# existing recorded frames and authoritative camera/game state.
	replay_focus=Vector3.INF
	replay_eye=Vector3.INF
	_apply_frame(lerpf(float(clip[0].clock),float(clip.back().clock),progress()))
	return true

func seek_seconds(seconds:float)->bool:
	return seek_fraction(progress()+seconds/maxf(0.001,playback_duration))

func _apply_frame(sample_clock:float,dt:float=0.0)->void:
	# Forward playback normally advances a single cursor. Also support
	# seeking backwards for debugging without changing the interpolation.
	var last:=clip.size()-1
	playback_index=clampi(playback_index,1,last)
	while playback_index<last and float(clip[playback_index].clock)<sample_clock:
		playback_index+=1
	while playback_index>1 and float(clip[playback_index-1].clock)>=sample_clock:
		playback_index-=1
	var a:Dictionary=clip[playback_index-1]
	var b:Dictionary=clip[playback_index]
	var blend:=clampf((sample_clock-float(a.clock))/maxf(0.0001,float(b.clock)-float(a.clock)),0,1)
	var a_rotations:PackedVector4Array=a.rotations
	var b_rotations:PackedVector4Array=b.rotations
	var a_transforms:Array[Transform3D]=a.rigs
	var b_transforms:Array[Transform3D]=b.rigs
	var visible_now:PackedByteArray=a.visible if blend<0.5 else b.visible
	var offset:=0
	for i in ghost_rigs.size():
		var rig:=ghost_rigs[i]
		rig.global_transform=a_transforms[i].interpolate_with(b_transforms[i],blend)
		rig.visible=bool(visible_now[i])
		var skeleton:=ghost_skeletons[i]
		for j in ghost_bone_counts[i]:
			var va:=a_rotations[offset]
			var vb:=b_rotations[offset]
			var qa:=Quaternion(va.x,va.y,va.z,va.w)
			var qb:=Quaternion(vb.x,vb.y,vb.z,vb.w)
			skeleton.set_bone_pose_rotation(j,qa.slerp(qb,blend))
			offset+=1
	ghost_ball.global_transform=Transform3D(a.ball).interpolate_with(Transform3D(b.ball),blend)
	apply_angle(dt)

# Same ghost frame, different actual viewpoint. No additional camera or
# recorded transforms, no physics, no replay-clock reset.
func apply_angle(dt:float=0.0)->void:
	if not is_instance_valid(replay_camera) or not is_instance_valid(ghost_ball): return
	var point:=ghost_ball.global_position
	var center:=point
	var actor_index:=int(clip_context.get("actor_index",-1))
	# If a real shooter is nearby, compose the athlete and ball together.
	# No synthetic actor or shot path and no change to live camera settings.
	if actor_index>=0 and actor_index<ghost_rigs.size() and ghost_rigs[actor_index].visible:
		var actor:=ghost_rigs[actor_index].global_position
		var separation:=actor-point
		separation.y=0.0
		center+=separation.limit_length(10.0)*0.26
	var end:=Transform3D(clip.back().ball).origin
	var attack:int=int(clip_context.get("team",-1))
	var side:float=-1.0 if attack==0 or (attack<0 and end.z<0.0) else 1.0
	var desired_eye:=center+Vector3(camera_side*21.0,8.5,camera_depth_offset)
	var aim:=center+Vector3(0,0.8,0)
	var lens:=53.0
	match angle_index:
		1:
			# Goal-side angle shows crossing and shooting body together.
			# Actual camera-facing roof occlusion is handled by StadiumDetail,
			# never by tilting the camera to compensate.
			desired_eye=center+Vector3(camera_side*7.0,7.5,side*11.0)
			lens=58.0
		2:
			desired_eye=center+Vector3(camera_side*12.0,27.0,camera_depth_offset)
			lens=66.0
	var blend:=1.0 if not replay_focus.is_finite() or dt<=0.0 else 1.0-exp(-dt*10.0)
	replay_focus=aim if not replay_focus.is_finite() else replay_focus.lerp(aim,blend)
	replay_eye=desired_eye if not replay_eye.is_finite() else replay_eye.lerp(desired_eye,blend)
	replay_camera.fov=lens
	StadiumCameraClearance.place(replay_camera,replay_eye,replay_focus)

func cycle_angle()->bool:
	if not active: return false
	angle_index=(angle_index+1)%ANGLE_LABELS.size()
	replay_focus=Vector3.INF
	replay_eye=Vector3.INF
	apply_angle()
	return true

func stop_playback()->void:
	active=false
	paused=false
	if is_instance_valid(live_camera):
		live_camera.make_current()
		StadiumCameraClearance.update_occlusion(live_camera)
	for row in live_layers:
		var node:Variant=row.node
		if is_instance_valid(node):
			node.layers=int(row.layers)
			if row.has("shadow"): node.cast_shadow=int(row.shadow)
	live_layers.clear()
	if is_instance_valid(ghost_root):
		ghost_root.hide()
		ghost_root.queue_free()
	ghost_root=null
	ghost_rigs.clear()
	ghost_skeletons.clear()
	ghost_bone_counts.clear()
	playback_index=1
	ghost_ball=null
	replay_camera=null
	live_camera=null

func progress()->float:
	return clampf(elapsed/maxf(0.001,playback_duration),0,1)
