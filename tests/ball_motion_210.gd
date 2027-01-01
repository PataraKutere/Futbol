extends SceneTree
## Real match fixture observes actual weighted boot/glove surfaces, preserving
## physics and contact counters. Same authored motion at 60 and 120 visual Hz.
const Player=preload("res://scripts/player.gd")
const Bridge=preload("res://scripts/player_anim_bridge.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var m
var checks:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("BALL_MOTION_210 "+label)
func point(p,index:int,hand:bool=false)->Vector3:
	var sk:Skeleton3D=p.athlete_skeleton
	sk.force_update_all_bone_transforms()
	var bone:int=p.joint_bones[index*6+(5 if hand else 2)]
	return sk.to_global(sk.get_bone_global_pose(bone)*(Vector3(0,-0.075,0) if hand else Vector3(0,-0.025,-0.14)))
func finite_skin(p)->bool:
	var sk:Skeleton3D=p.athlete_skeleton
	sk.force_update_all_bone_transforms()
	for j in range(sk.get_bone_count()):
		if not sk.get_bone_global_pose(j).is_finite(): return false
	return true
func reset(p)->void:
	p.clear_tackle()
	p.position=Vector3(0,0.02,0)
	p.velocity=Vector3.ZERO
	p.facing=Vector3.FORWARD if p.team==0 else Vector3.BACK
	p.rig.rotation.y=0.0 if p.team==0 else PI
	p.dribble_weight=0.0
	for i in 20: p.animate(1.0/60.0,0.0,Vector3.ZERO)
func sample_dribble(hz:int)->void:
	var p=m.user
	reset(p)
	var dt:=1.0/float(hz)
	p.dribble_weight=1.0
	p.velocity=Vector3.FORWARD*3.0
	var before_sum:=0.0
	var after_sum:=0.0
	var samples:=0
	var serial:int=p.anim_bridge.contacts
	var root_before:Vector3=p.position
	for i in range(hz):
		p.visual_dribble_target=Vector3.INF
		p.animate(dt,3.0,p.velocity)
		# Ball samples are measured in scene coordinates and the exact
		# same skeleton pose is compared before/after the render-only fit.
		var target:Vector3=p.position+Vector3(0,0.11,-0.64)
		var foot:=0 if cos(p.phase*TAU)>0.0 else 1
		var before:=absf(point(p,foot).distance_to(target)-0.11)
		p.visual_dribble_target=target
		p.blend_dribble_boot(3.0)
		p.sync_skin()
		if p.visual_dribble_tap_weight>0.65:
			before_sum+=before
			after_sum+=absf(point(p,foot).distance_to(target)-0.11)
			samples+=1
	check(samples>5 and after_sum<before_sum*0.6,"ball-informed fit reduces weighted dribble surface gap "+str(hz))
	check(p.position==root_before and p.velocity==Vector3.FORWARD*3 and p.anim_bridge.contacts==serial and finite_skin(p),"gait does not manufacture physics contacts "+str(hz))
	print("DRIBBLE_FIT hz=",hz," samples=",samples," before_m=",before_sum/maxi(1,samples)," after_m=",after_sum/maxi(1,samples))
func receive_case(hz:int)->void:
	var p=m.user
	reset(p)
	var dt:=1.0/float(hz)
	var root_before:Vector3=p.position
	var target:Vector3=p.position+Vector3(0.18,0.11,-0.48)
	var contacts:int=p.anim_bridge.contacts
	p.begin_receive(Vector3(0,0,19),0.8,"pressure_cushion",target,0.7)
	var foot:int=p.receive_leg_override
	var initial:=absf(point(p,foot).distance_to(target)-0.11)
	var min_drop:=0.0
	for i in roundi(0.42*hz):
		p.animate(dt,0.0,Vector3.ZERO)
		min_drop=minf(min_drop,p.rig.position.y)
	check(initial<0.045 and min_drop< -0.025,"fast receive visibly loads body after exact impact "+str(hz))
	check(p.position==root_before and p.anim_bridge.contacts==contacts+1 and finite_skin(p) and p.anim_bridge.active==Bridge.Action.LOCOMOTION,"receive recovery remains one contact and no root shift "+str(hz))
	print("RECEIVE_LOAD hz=",hz," surface_m=",initial," dip_m=",min_drop)
func glove_case(hz:int,side:int)->void:
	var p=m.team_keeper(side)
	reset(p)
	var dt:=1.0/float(hz)
	var pos:Vector3=p.position
	var target:=pos+Vector3(0.65,0.80,-0.15 if side==0 else 0.15)
	p.save_height=target.y
	p.begin_save(1.0,18.0,2.0,false,true)
	var foot:=1 if side==0 else 0
	var before:=absf(point(p,foot,true).distance_to(target)-0.11)
	var serial:int=p.anim_bridge.contacts
	p.begin_save(1.0,18.0,2.0,false,true,"",target)
	var after:=INF
	for j in 2:
		if p.glove_impact_weights[j]: after=minf(after,absf(point(p,j,true).distance_to(target)-0.11))
	check(after<0.035 and after<before,"weighted glove reaches actual ball surface in both goals "+str(hz)+"/"+str(side))
	for i in roundi(0.55*hz): p.animate(dt,0.0,Vector3.ZERO)
	check(p.position==pos and p.anim_bridge.contacts==serial+1 and p.glove_impact_pose.is_empty() and finite_skin(p),"keeper lands and recovers without root teleport "+str(hz)+"/"+str(side))
	print("GLOVE_FIT hz=",hz," side=",side," before_m=",before," after_m=",after)
func live_dribble()->void:
	var p=m.user
	for q in m.players:
		q.position=Vector3(28 if q.team==0 else -28,0.02,30 if q.team==0 else -30)
		q.velocity=Vector3.ZERO
		q.clear_tackle()
	reset(p)
	p.dribble_weight=1.0
	m.reset_ball(Vector3(0,0.12,-0.55))
	m.restart=""
	m.carrier=p
	m.last_touch=p.team
	m.ball.freeze=false
	m.on_field=true
	m.finished=false
	m.clock=10.0
	m.half=false
	m.held_by=p
	m.claim_lock=0.0
	m.touch_delay=0.0
	m.cooldown=0.0
	m.skill_move_cooldown=0.0
	m.controls.clear_input()
	m.controls.sync_input_mode()
	m.controls.layout()
	var analog:Vector2=m.controls.analog_center()
	var vector:=Vector2(Vector3.FORWARD.dot(m.controls.camera_pitch_axis(Vector2.RIGHT)),Vector3.FORWARD.dot(m.controls.camera_pitch_axis(Vector2.DOWN)))
	var e:=InputEventScreenTouch.new()
	e.index=51
	e.position=analog
	e.pressed=true
	root.push_input(e,true)
	var move:=InputEventScreenDrag.new()
	move.index=51
	move.position=analog+vector*70.0
	root.push_input(move,true)
	var samples:=0
	for i in 30:
		await physics_frame
		m._physics_process(1.0/60.0)
		if p.visual_dribble_tap_weight>0.1: samples+=1
	check(samples>0 and p.visual_dribble_target.is_finite() and p.position.z< -0.8,"live career analog movement samples real ball and weighted taps")
	e.pressed=false
	root.push_input(e,true)
	var button:Vector2=m.controls.skill_button.get_center()
	var tap:=InputEventScreenTouch.new()
	tap.index=52
	tap.position=button
	tap.pressed=true
	root.push_input(tap,true)
	tap.pressed=false
	root.push_input(tap,true)
	var serial:int=p.anim_bridge.contacts
	var touched:=false
	for i in 15:
		await physics_frame
		m._physics_process(1.0/60.0)
		if p.anim_bridge.contacts>serial:
			touched=true
			break
	check(touched and p.anim_bridge.contacts==serial+1 and p.impact_target.is_finite(),"real tap produces one skill impulse and matching visual target")
	if touched and p.impact_leg>=0:
		var gap:=absf(point(p,p.impact_leg).distance_to(p.impact_target)-0.11)
		check(gap<0.065,"live skill boot meets actual contact")
		print("LIVE_FEINT weighted_surface_gap_m=",gap)
	else: check(false,"live skill reach")
func live_keeper()->void:
	var p=m.team_keeper(0)
	for q in m.players:
		q.position=Vector3(25 if q.team==0 else -25,0.02,0)
	reset(p)
	var start:=Vector3(0,0.112,43.5)
	var end:=Vector3(0,0.112,52.5)
	m.reset_ball(start)
	m.restart=""
	m.ball.freeze=false
	m.last_touch=1
	m.touch_delay=0.0
	p.position=Vector3(0,0.02,m.keeper_depth(start,-1.0))
	p.velocity=Vector3.ZERO
	m.match_rng.seed=100
	m.keeper_contact_index[0]=0
	var saves:int=m.saves
	var serial:int=p.anim_bridge.contacts
	m.ball.strike((end-start).normalized(),23.0,0.0)
	for i in 90:
		await physics_frame
		m.keeper_step(p,-1.0,1.0/60.0)
		if m.saves>saves: break
	check(m.saves==saves+1 and p.anim_bridge.contacts==serial+1 and p.glove_impact_target.is_finite(),"actual rolling shot dispatches one accepted keeper visual event")
	if p.glove_impact_target.is_finite():
		var gap:=INF
		for j in 2:
			if p.glove_impact_weights[j]: gap=minf(gap,absf(point(p,j,true).distance_to(p.glove_impact_target)-0.11))
		print("LIVE_KEEPER form=",p.save_form," weighted_surface_gap_m=",gap)
		check(gap<0.22 and finite_skin(p),"actual low-save glove geometry stays anatomical")
func run()->void:
	Profile.current=Profile.defaults()
	Career.current=Career.fresh()
	var club:Dictionary=Career.academy_clubs()[0]
	Career.current.club=club.id
	Career.session={"kind":"academy","club":club.id,"serial":1}
	root.size=Vector2i(1280,576)
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	for hz in [60,120]:
		sample_dribble(hz)
		receive_case(hz)
		for side in [0,1]: glove_case(hz,side)
	await live_dribble()
	await live_keeper()
	print("BALL_MOTION_210 ",checks-failures,"/",checks)
	m.queue_free()
	await process_frame
	quit(failures)
