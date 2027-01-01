extends SceneTree
const Replay=preload("res://scripts/match_replay.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MOBILE_200 ",label)
	else:
		failures+=1
		push_error("MOBILE_200 "+label)

# Exact f658470 capture algorithm, retained solely as a comparison fixture.
class LegacyReplay:
	const SAMPLE_INTERVAL:=1.0/12.0
	const CAPACITY:=49
	var ring:Array[Dictionary]=[]
	var ring_sources:Array[Node3D]=[]
	var last_sample:=-100.0
	func clear_history(_clear_clip:bool=false)->void:
		ring.clear()
		ring_sources.clear()
		last_sample=-100.0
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


# Exact old per-slot native update path.
class LegacyShadow extends MultiMeshInstance3D:
	var roster:Array=[]
	var last_positions:=PackedVector3Array()
	var last_visible:=PackedInt64Array()
	var writes:=0
	func update_shadows()->void:
		if multimesh==null: return
		var count:=0
		for actor in roster:
			if not is_instance_valid(actor) or not actor.is_visible_in_tree() or actor.discipline_dismissed: continue
			var point:Vector3=actor.global_position
			# A header/dive pose can raise the rig, but its contact shadow
			# stays on the pitch, never travels through the air with the body.
			point.y=0.052
			var local:=to_local(point)
			if last_positions[count]!=local or last_visible[count]!=int(actor.get_instance_id()):
				multimesh.set_instance_transform(count,Transform3D(Basis.IDENTITY,local))
				writes+=1
				last_positions[count]=local
				last_visible[count]=int(actor.get_instance_id())
			count+=1
		if multimesh.visible_instance_count!=count:
			multimesh.visible_instance_count=count

func run()->void:
	Profile.current=Profile.defaults()
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.session={"kind":"bench","club":"marmara","serial":1}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var batch=m.get_node("AthleteContactShadows")
	batch.set_process(false)
	batch.update_shadows()
	check(not m.on_field and batch.roster[m.user_slot_index]==m.substitute and batch.last_visible.has(m.substitute.get_instance_id()) and not batch.last_visible.has(m.user.get_instance_id()),"real bench replacement has actual shadow, no benched-user ghost")
	var replay=m.match_replay
	replay.clear_history(true)
	replay.capture(1.0,m.players,m.referee,m.ball,true)
	var before:int=replay.capture_topology_rebuilds
	m.enter_from_bench()
	batch.update_shadows()
	check(m.on_field and batch.roster[m.user_slot_index]==m.user and batch.last_visible.has(m.user.get_instance_id()),"actual substitution refreshes live shadow slots")
	replay.capture(1.1,m.players,m.referee,m.ball,true)
	check(replay.ring.size()==1 and replay.capture_topology_rebuilds==before+1,"actual substitution rebuilds replay topology and invalidates old frames")
	var old_shadow:=LegacyShadow.new()
	m.add_child(old_shadow)
	old_shadow.roster=m.players
	old_shadow.multimesh=MultiMesh.new()
	old_shadow.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	old_shadow.multimesh.mesh=PlaneMesh.new()
	old_shadow.multimesh.instance_count=m.players.size()
	old_shadow.last_positions.resize(m.players.size())
	old_shadow.last_positions.fill(Vector3.INF)
	old_shadow.last_visible.resize(m.players.size())
	old_shadow.last_visible.fill(-1)
	var old_replay:=LegacyReplay.new()
	replay.clear_history(true)
	var start_rebuild:int=replay.capture_topology_rebuilds
	var old_replay_us:=0
	var new_replay_us:=0
	var old_shadow_us:=0
	var new_shadow_us:=0
	var exact:=true
	var uploads:int=batch.matrix_uploads
	var writes:int=old_shadow.writes
	for tick in 600:
		# Identical moving, animated production scene actors. Time only each
		# presentation implementation, alternating order to minimize bias.
		for i in m.players.size():
			var p=m.players[i]
			p.position=Vector3(sin(float(tick)*0.022+float(i))*28.0,0.03,cos(float(tick)*0.022+float(i))*46.0)
		m.user.athlete_skeleton.set_bone_pose_rotation(0,Quaternion(Vector3.UP,0.001*float(tick)))
		var t:=Time.get_ticks_usec()
		var clock:=10.0+float(tick)/12.0
		if tick%2==0:
			old_shadow.update_shadows()
			old_shadow_us+=Time.get_ticks_usec()-t
			t=Time.get_ticks_usec()
			batch.update_shadows()
			new_shadow_us+=Time.get_ticks_usec()-t
			t=Time.get_ticks_usec()
			old_replay.capture(clock,m.players,m.referee,m.ball,true)
			old_replay_us+=Time.get_ticks_usec()-t
			t=Time.get_ticks_usec()
			replay.capture(clock,m.players,m.referee,m.ball,true)
			new_replay_us+=Time.get_ticks_usec()-t
		else:
			batch.update_shadows()
			new_shadow_us+=Time.get_ticks_usec()-t
			t=Time.get_ticks_usec()
			old_shadow.update_shadows()
			old_shadow_us+=Time.get_ticks_usec()-t
			t=Time.get_ticks_usec()
			replay.capture(clock,m.players,m.referee,m.ball,true)
			new_replay_us+=Time.get_ticks_usec()-t
			t=Time.get_ticks_usec()
			old_replay.capture(clock,m.players,m.referee,m.ball,true)
			old_replay_us+=Time.get_ticks_usec()-t
		exact=exact and batch.last_positions==old_shadow.last_positions and batch.last_visible==old_shadow.last_visible
		var a:Dictionary=old_replay.ring.back()
		var b:Dictionary=replay.ring.back()
		exact=exact and a.rigs==b.rigs and a.visible==b.visible and a.ball==b.ball and a.clock==b.clock and a.rotations.size()==b.rotations.size()*4
		for i in b.rotations.size():
			var q:Vector4=b.rotations[i]
			exact=exact and q==Vector4(a.rotations[i*4],a.rotations[i*4+1],a.rotations[i*4+2],a.rotations[i*4+3])
	check(exact,"600 moving-frame shadow positions and every recorded quaternion component exactly match previous implementation")
	check(replay.capture_topology_rebuilds==start_rebuild+1 and replay.ring.size()==old_replay.ring.size(),"stable roster caches topology without reducing capture frequency/history")
	check(batch.matrix_uploads-uploads==600 and old_shadow.writes-writes>12000,"moving scene submits one matrix buffer instead of 22 separate slot updates")
	var stationary:int=batch.matrix_uploads
	for i in 30: batch.update_shadows()
	check(batch.matrix_uploads==stationary,"stationary scene has no redundant matrix upload")
	print("MOBILE_200_HOST_BENCH frames=600 shadow_old_us=",old_shadow_us," shadow_new_us=",new_shadow_us," replay_old_us=",old_replay_us," replay_new_us=",new_replay_us," shadow_old_writes=",old_shadow.writes-writes," shadow_new_uploads=",batch.matrix_uploads-uploads)
	m.queue_free()
	await process_frame
	print("MOBILE_200 ",checks-failures,"/",checks)
	quit(0 if failures==0 else 1)
