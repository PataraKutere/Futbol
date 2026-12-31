extends Node3D
## Presentation-only match replay. Never writes a live body's transform, velocity,
## clock, score, animation state, RNG or input. The stadium is rendered once.
const SAMPLE_INTERVAL := 1.0/12.0
const CAPACITY := 49 # <=4 seconds of live motion
const LIVE_HIDE_LAYER := 1 << 18
const ALL_3D_LAYERS := (1 << 20)-1
const CLIP_MAX_AGE := 18.0

var ring:Array[Dictionary]=[]
var ring_sources:Array[Node3D]=[]
var clip:Array[Dictionary]=[]
var clip_sources:Array[Node3D]=[]
var clip_title:="GOL"
var clip_context:Dictionary={}
const ANGLE_LABELS:Array[String]=["YAN", "KALE", "TAKTİK"]
var angle_index:=0
var clip_clock:=-100.0
var last_sample:=-100.0
var active:=false
var elapsed:=0.0
var playback_duration:=0.0
var ghost_root:Node3D
var ghost_rigs:Array[Node3D]=[]
var ghost_skeletons:Array[Skeleton3D]=[]
var ghost_ball:Node3D
var replay_camera:Camera3D
var live_camera:Camera3D
var live_layers:Array[Dictionary]=[]
var camera_side:=1.0
var camera_depth_offset:=11.0

func clear_history(clear_clip:bool=false)->void:
	ring.clear()
	ring_sources.clear()
	last_sample=-100.0
	if clear_clip:
		clip.clear()
		clip_sources.clear()
		clip_context.clear()
		clip_clock=-100.0

func roster(players:Array,official:Node3D)->Array[Node3D]:
	var result:Array[Node3D]=[]
	for p in players:
		if is_instance_valid(p): result.append(p)
	if is_instance_valid(official): result.append(official)
	return result

func capture(clock:float,players:Array,official:Node3D,ball:Node3D,force:bool=false)->void:
	if not is_instance_valid(ball) or not is_instance_valid(ball.shell): return
	if not force and clock>=last_sample and clock-last_sample<SAMPLE_INTERVAL-0.0001: return
	# The substitution slot may be replaced and freed; never apply another
	# player's skeleton/kit to old frames. Clear history at roster changes.
	var sources:=roster(players,official)
	if sources!=ring_sources:
		clear_history()
		ring_sources=sources
	if last_sample>clock+0.001:
		clear_history(true)
		ring_sources=sources
	var transforms:Array[Transform3D]=[]
	var rotations:=PackedFloat32Array()
	var visibility:=PackedByteArray()
	var count:=0
	for p in ring_sources:
		if not is_instance_valid(p.rig) or not is_instance_valid(p.athlete_skeleton): return
		count+=p.athlete_skeleton.get_bone_count()
	rotations.resize(count*4)
	var offset:=0
	for p in ring_sources:
		if not is_instance_valid(p.rig) or not is_instance_valid(p.athlete_skeleton): return
		transforms.append(p.rig.global_transform)
		visibility.append(1 if p.rig.is_visible_in_tree() else 0)
		var skeleton:Skeleton3D=p.athlete_skeleton
		for j in range(skeleton.get_bone_count()):
			var q:=skeleton.get_bone_pose_rotation(j)
			rotations[offset]=q.x
			rotations[offset+1]=q.y
			rotations[offset+2]=q.z
			rotations[offset+3]=q.w
			offset+=4
	var frame:Dictionary={"clock":clock,"rigs":transforms,"rotations":rotations,"visible":visibility,"ball":ball.shell.global_transform}
	# A saved shot can be classified in the same physics tick as the last
	# observation; replace rather than fabricate a duplicate timestamp.
	if not ring.is_empty() and absf(float(ring.back().clock)-clock)<0.0001:
		ring[ring.size()-1]=frame
	else:
		# While stopped or at halftime the clock never advances. No windup
		# or arranged-restart position contaminates the old match segment.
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
	clip_title=title
	clip_clock=clock
	# One event context only: no archive or artificial statistics.
	clip_context=context.duplicate(true)

func available(clock:float)->bool:
	if clip.size()<2 or clock-clip_clock>CLIP_MAX_AGE: return false
	for p in clip_sources:
		if not is_instance_valid(p): return false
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

func start_playback(clock:float,camera:Camera3D,ball:Node3D,live_nodes:Array,budget:float)->bool:
	if active or not available(clock) or budget<0.3: return false
	live_camera=camera
	ghost_root=Node3D.new()
	ghost_root.name="ReplayVisuals"
	add_child(ghost_root)
	ghost_rigs.clear()
	ghost_skeletons.clear()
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
	playback_duration=minf(maxf(0.32,float(clip.back().clock)-float(clip[0].clock)),budget)
	var end:Vector3=Transform3D(clip.back().ball).origin
	camera_side=-1.0 if end.x>0 else 1.0
	camera_depth_offset=-11.0 if end.z>0 else 11.0
	_apply_frame(float(clip[0].clock))
	return true

func update_playback(dt:float)->void:
	if not active: return
	elapsed+=maxf(0,dt)
	if elapsed>=playback_duration:
		stop_playback()
		return
	var sample_clock:=lerpf(float(clip[0].clock),float(clip.back().clock),elapsed/playback_duration)
	_apply_frame(sample_clock)

func _apply_frame(sample_clock:float)->void:
	var a:Dictionary=clip[0]
	var b:Dictionary=clip.back()
	for i in range(1,clip.size()):
		if float(clip[i].clock)>=sample_clock:
			a=clip[i-1]
			b=clip[i]
			break
	var blend:=clampf((sample_clock-float(a.clock))/maxf(0.0001,float(b.clock)-float(a.clock)),0,1)
	var offset:=0
	for i in range(ghost_rigs.size()):
		var rig:=ghost_rigs[i]
		rig.global_transform=Transform3D(a.rigs[i]).interpolate_with(Transform3D(b.rigs[i]),blend)
		rig.visible=bool(a.visible[i] if blend<0.5 else b.visible[i])
		var skeleton:=ghost_skeletons[i]
		for j in range(skeleton.get_bone_count()):
			var qa:=Quaternion(float(a.rotations[offset]),float(a.rotations[offset+1]),float(a.rotations[offset+2]),float(a.rotations[offset+3]))
			var qb:=Quaternion(float(b.rotations[offset]),float(b.rotations[offset+1]),float(b.rotations[offset+2]),float(b.rotations[offset+3]))
			skeleton.set_bone_pose_rotation(j,qa.slerp(qb,blend))
			offset+=4
	ghost_ball.global_transform=Transform3D(a.ball).interpolate_with(Transform3D(b.ball),blend)
	apply_angle()

# Same ghost frame, different actual viewpoint. No additional camera or
# recorded transforms, no physics, no replay-clock reset.
func apply_angle()->void:
	if not is_instance_valid(replay_camera) or not is_instance_valid(ghost_ball): return
	var point:=ghost_ball.global_position
	var camera_pos:=Vector3(clampf(point.x+camera_side*21.0,-32,32),7.0,clampf(point.z+camera_depth_offset,-50,50))
	var aim:=point+Vector3(0,0.8,0)
	var lens:=53.0
	match angle_index:
		1:
			# In front of the goal-line or behind the attacking path;
			# stay inside playable stadium bounds instead of clipping net.
			var end:=Transform3D(clip.back().ball).origin
			var side:float=-1.0 if end.z<0.0 else 1.0
			camera_pos=Vector3(clampf(point.x+camera_side*6.0,-30,30),5.8,clampf(point.z+side*15.0,-51.0,51.0))
			if absf(camera_pos.z-point.z)<6.0: camera_pos.z=clampf(point.z-side*12.0,-51,51)
			lens=58.0
		2:
			camera_pos=Vector3(clampf(point.x+camera_side*12.0,-32,32),27.0,clampf(point.z+camera_depth_offset,-50,50))
			lens=66.0
	replay_camera.global_position=camera_pos
	replay_camera.fov=lens
	replay_camera.look_at(aim)

func cycle_angle()->bool:
	if not active: return false
	angle_index=(angle_index+1)%ANGLE_LABELS.size()
	apply_angle()
	return true

func stop_playback()->void:
	active=false
	if is_instance_valid(live_camera): live_camera.make_current()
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
	ghost_ball=null
	replay_camera=null
	live_camera=null

func progress()->float:
	return clampf(elapsed/maxf(0.001,playback_duration),0,1)
