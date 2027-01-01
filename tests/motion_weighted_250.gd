extends SceneTree
## Actual weighted poses and a legal collision path; no synthetic contacts.
const Player=preload("res://scripts/player.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS MOTION_WEIGHTED_250 ",label)
	else:
		failures+=1
		push_error("MOTION_WEIGHTED_250 "+label)

func boot_data(actor)->Dictionary:
	var mesh:Mesh=actor.athlete_mesh.mesh
	var skin:Skin=actor.athlete_mesh.skin
	var sk:Skeleton3D=actor.athlete_skeleton
	var a:Array
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name=="boots": a=mesh.surface_get_arrays(i)
	var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var bind_bones:=PackedInt32Array()
	var binds:Array[Transform3D]=[]
	for i in skin.get_bind_count():
		bind_bones.append(sk.find_bone(skin.get_bind_name(i)))
		binds.append(skin.get_bind_pose(i))
	return {"vertices":a[Mesh.ARRAY_VERTEX],"bones":bones,"weights":a[Mesh.ARRAY_WEIGHTS],"bind_bones":bind_bones,"binds":binds}
func sole_height(actor,data:Dictionary,index:int)->float:
	var sk:Skeleton3D=actor.athlete_skeleton
	sk.force_update_all_bone_transforms()
	var transforms:Array[Transform3D]=[]
	for j in data.binds.size():
		transforms.append(sk.get_bone_global_pose(data.bind_bones[j])*data.binds[j])
	var vertices:PackedVector3Array=data.vertices
	var weights:PackedFloat32Array=data.weights
	var bones:PackedInt32Array=data.bones
	var minimum:=INF
	for k in vertices.size():
		if (vertices[k].x<0.0)!=(index==0): continue
		var local:=Vector3.ZERO
		for w in 4:
			var ix:=k*4+w
			if weights[ix]>0.0: local+=(transforms[bones[ix]]*vertices[k])*weights[ix]
		minimum=minf(minimum,sk.to_global(local).y)
	return minimum

func kick_plant(hz:int,foot:int)->Dictionary:
	var p=Player.new()
	root.add_child(p)
	p.setup(0,Vector3.ZERO,false,9,{"height":178,"weight":70,"speed":60,"physical":60,"dribble":60,"stamina":60})
	p.position=Vector3(0,0.02,0)
	p.rig.rotation.y=0.0
	p.facing=Vector3.FORWARD
	# Actual procedural gait: wait for the non-striking boot to swing.
	# Use actual movement in a fixed-step physics fixture, not invented IK.
	var dt:=1.0/float(hz)
	var support:=1-foot
	var initial_gap:=0.0
	for i in range(hz*2):
		await physics_frame
		p.drive(Vector3.FORWARD,true,dt)
		initial_gap=p.ankle_world(support).y-p.grounded_ankle_y()
		if initial_gap>0.060 and not p.planted[support]: break
	check(initial_gap>0.060,"actual swing boot before kick "+str([hz,foot]))
	var serial:int=p.anim_bridge.contacts
	var origin:Vector3=p.position
	p.set_contact_foot(foot)
	check(p.begin_kick_windup(0.72,"shot","NORMAL",false,6),"selected striking foot and timed preparation "+str([hz,foot]))
	var anchor:Vector3=p.windup_anchor
	check(absf(anchor.y-p.grounded_ankle_y())<0.0001,"preparation target grounded, not frozen airborne "+str([hz,foot]))
	var maximum_error:=0.0
	var settle_gap:=INF
	for i in range(1,6):
		check(not p.anim_bridge.advance_windup(),"no impact before sixth authoritative tick")
		for j in roundi(float(hz)/60.0): p.animate(dt,0.0,Vector3.ZERO)
		if i>=4:
			settle_gap=absf(p.ankle_world(support).y-anchor.y)
			maximum_error=maxf(maximum_error,p.ankle_world(support).distance_to(anchor))
		check(p.anim_bridge.contacts==serial and p.position==origin,"visual-only windup before physical release")
	var before:Vector3=p.ankle_world(support)
	var data:=boot_data(p)
	var sole_before:=sole_height(p,data,support)
	check(p.anim_bridge.advance_windup(),"same sixth contact tick")
	p.begin_kick(0.72,0.55,"shot","NORMAL",false,p.position+Vector3(0.10,0.12,-0.5),Vector3.FORWARD)
	var drift:=p.ankle_world(support).distance_to(before)
	var sole_after:=sole_height(p,data,support)
	check(p.anim_bridge.contacts==serial+1 and p.anim_bridge.impact_frame==6 and p.striking_foot()==foot,"single physical contact accepted on chosen foot")
	check(p.position==origin and settle_gap<0.020 and maximum_error<0.030 and drift<0.045,"world support settles and remains through impact")
	check(sole_before>=-0.006 and sole_before<=0.018 and sole_after>=-0.006 and sole_after<=0.018,"actual weighted sole remains on grass through windup to contact")
	print("MOTION_KICK_PLANT hz=",hz," foot=",foot," initial=",initial_gap," settled=",settle_gap," max_error=",maximum_error," impact_drift=",drift," sole_mm=",sole_before*1000,"..",sole_after*1000)
	p.cancel_kick_windup()
	p.clear_tackle()
	check(not p.windup_anchor.is_finite() and not p.windup_plant_start.is_finite(),"whistle clears all visual preparation")
	p.queue_free()
	await process_frame
	return {"settle":settle_gap,"drift":drift}

func reflex(hz:int,team:int)->void:
	var p=Player.new()
	root.add_child(p)
	p.setup(team,Vector3.ZERO,true,1,{"height":190,"weight":82,"defense":75})
	p.rig.rotation.y=0 if team==0 else PI
	p.facing=Vector3.FORWARD if team==0 else Vector3.BACK
	var dt:=1.0/float(hz)
	for i in range(roundi(hz*0.2)): p.animate(dt,0.0,Vector3.ZERO)
	var neutral:Vector3=p.arms[1].rotation
	var serial:int=p.anim_bridge.contacts
	p.glove_side=1.0
	p.save_height=0.40
	p.dive_time=0.18
	p.animate(dt,0.0,Vector3.ZERO)
	var initial:float=p.keeper_visual_extension
	var lead:=1 if team==0 else 0
	for i in range(roundi(hz*0.16)): p.animate(dt,0.0,Vector3.ZERO)
	var settled:float=p.keeper_visual_extension
	var low:float=p.arms[lead].rotation.x
	var lateral:float=absf(p.arms[lead].rotation.z)-absf(p.arms[1-lead].rotation.z)
	check(initial>0.0 and initial<0.65 and settled>0.90 and lateral>0.20,"smooth, mirrored directional anticipation "+str([hz,team]))
	p.save_height=1.95
	for i in range(roundi(hz*0.20)): p.animate(dt,0.0,Vector3.ZERO)
	var high:float=p.arms[lead].rotation.x
	check(high>low+0.65 and p.anim_bridge.contacts==serial and p.position==Vector3.ZERO,"real predicted height changes weighted glove pose without phantom contact")
	p.dive_time=0.0
	for i in range(roundi(hz*0.25)): p.animate(dt,0.0,Vector3.ZERO)
	check(p.keeper_visual_extension<0.01 and absf(p.keeper_visual_side)<0.01,"missed anticipation returns to ready stance")
	p.flush_skin_pose()
	var actual:Quaternion=p.athlete_skeleton.get_bone_pose_rotation(p.joint_bones[lead*6+3])
	check(actual.is_equal_approx(Quaternion.from_euler(p.arms[lead].rotation)),"actual weighted arm uses authored pose")
	print("MOTION_KEEPER hz=",hz," team=",team," low=",low," high=",high," first=",initial," settled=",settled," neutral=",neutral)
	p.clear_tackle()
	check(p.keeper_visual_extension==0.0,"whistle resets reflex")
	p.queue_free()
	await process_frame

func actual_shoulder()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.reset_match_discipline()
	m.flagged.clear()
	m.clock=5.0
	m.half=false
	m.restart=""
	m.finished=false
	m.on_field=true
	m.controls.clear_input()
	m.cooldown=0.0
	m.claim_lock=0.0
	m.touch_delay=0.0
	for i in m.players.size():
		var player:CharacterBody3D=m.players[i]
		player.position=Vector3(23 if player.team==0 else -23,0.02,16+float(i%11)*2)
		player.velocity=Vector3.ZERO
		player.clear_tackle()
		player.stamina=1.0
		player.tackle_cooldown=3.0
		player.duel_body_contacts.clear()
		player.duel_motion_frame=-1
	var victim:CharacterBody3D=m.user
	var actor:CharacterBody3D=m.players[13]
	victim.position=Vector3(0,0.02,0)
	victim.facing=Vector3.FORWARD
	victim.rig.rotation.y=0.0
	victim.identity["physical"]=42
	actor.identity["physical"]=85
	actor.identity["speed"]=85
	actor.position=Vector3(-1.22,0.02,0)
	actor.velocity=Vector3.RIGHT*6.5
	actor.facing=Vector3.RIGHT
	m.reset_ball(Vector3(-0.28,0.12,-0.58))
	m.ball.freeze=false
	m.carrier=victim
	m.last_touch=victim.team
	m.held_by=victim
	m.held_time=1.0
	m.claim_lock=0.0
	check(not m.resolve_controlled_shoulder() and victim.shoulder_reaction_time==0.0,"proximity alone never causes visual recoil")
	var released:=false
	for i in range(20):
		await physics_frame
		actor.drive(Vector3.RIGHT,true,1.0/60.0)

		m.resolve_actual_rear_impact()
		if m.resolve_controlled_shoulder():
			released=true
			break
	print("SHOULDER_CASE released=",released," actor=",actor.position," victim=",victim.position," ball=",m.ball.position," carrier=",m.carrier," restart=",m.restart," contacts=",actor.duel_body_contacts.size()," frame=",actor.duel_motion_frame)
	check(released and m.carrier==null and victim.shoulder_reaction_time>0.0 and actor.shoulder_reaction_time>0.0,"actual accepted capsule duel drives both weighted reactions")
	var body:Vector3=victim.position
	var ball:Vector3=m.ball.position
	var contacts:int=victim.anim_bridge.contacts
	var roll:=0.0
	for i in range(5):
		victim.animate(1.0/60.0,0.0,Vector3.ZERO)
		actor.animate(1.0/60.0,0.0,Vector3.ZERO)
		roll=maxf(roll,absf(victim.upper_balance.z))
	check(roll>0.07 and victim.position==body and m.ball.position==ball and victim.anim_bridge.contacts==contacts,"readable body recoil without movement or synthetic ball touch")
	victim.athlete_skeleton.force_update_all_bone_transforms()
	check(victim.athlete_skeleton.get_bone_pose_rotation(victim.torso_bone).is_equal_approx(Quaternion.from_euler(victim.upper_balance)),"weighted torso follows actual contact response")
	for i in range(25): victim.animate(1.0/60.0,0.0,Vector3.ZERO)
	check(victim.shoulder_reaction_time==0.0 and absf(victim.upper_balance.z)<0.04,"duel recoil decays into ordinary gait")
	m.queue_free()
	await process_frame

func run()->void:
	var ground:=StaticBody3D.new()
	root.add_child(ground)
	ground.position.y=-0.5
	var collision:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(100,1,100)
	collision.shape=shape
	ground.add_child(collision)
	for hz in [60,120]:
		Engine.physics_ticks_per_second=hz
		for side in [0,1]:
			await kick_plant(hz,side)
			await reflex(hz,side)
	ground.queue_free()
	await process_frame
	Engine.physics_ticks_per_second=60
	await actual_shoulder()
	print("MOTION_WEIGHTED_250 %d/%d"%[checks-failures,checks])
	quit(failures)
