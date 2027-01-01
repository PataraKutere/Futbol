extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Pose=preload("res://scripts/receive_pose_profile.gd")
var m
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS OPEN_PLAY_110 ",label)
	else:
		failures+=1
		push_error("OPEN_PLAY_110 "+label)

func setup(team:int,flank:float)->Array:
	m.reset_ball(Vector3(flank*26.4,0.12,(-1.0 if team==0 else 1.0)*45.0))
	m.restart=""
	m.finished=false
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	var side:float=-1 if team==0 else 1
	for p in m.players:
		p.position=Vector3(-flank*30.0,0.02,side*50.0 if p.team!=team else -side*40.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.stamina=1.0
	var passer:CharacterBody3D=m.players[team*11+2]
	var runners:Array=[]
	for p in m.players:
		if p.team==team and p!=passer and p!=m.user and not p.is_keeper and absf(p.home.z)<27.0:
			runners.append(p)
	passer.position=Vector3(flank*27,0.02,side*45)
	passer.facing=Vector3(-flank,0,0)
	passer.rig.rotation.y=PI/2*flank
	runners[0].position=Vector3(flank*7,0.02,side*45)
	runners[1].position=Vector3(0,0.02,side*39.0)
	m.carrier=passer
	m.held_by=passer
	m.held_time=1.2
	m.open_box_runs.clear()
	m.open_box_carrier=null
	return [passer,runners[0],runners[1],runners[2]]

func scenario(team:int,flank:float)->void:
	var actors:=setup(team,flank)
	var passer:CharacterBody3D=actors[0]
	var high:CharacterBody3D=actors[1]
	var low:CharacterBody3D=actors[2]
	var far:CharacterBody3D=actors[3]
	var side:float=-1 if team==0 else 1
	await physics_frame
	m.refresh_open_box_runs()
	check(m.open_box_runs.size()==2 and m.open_box_runs.has(high) and m.open_box_runs.has(low),"two actual distinct open-play runners")
	check(Vector3(m.open_box_runs[high]).distance_to(Vector3(m.open_box_runs[low]))>6.0 and not m.open_box_runs.has(m.user),"separate lanes, user not commandeered")
	var saved:Dictionary=m.open_box_runs.duplicate()
	m.ai_tick+=1
	m.refresh_open_box_runs()
	check(m.open_box_runs==saved,"stable cached assignment")
	var far_old:=far.position
	far.position=Vector3(-flank*8,0.02,side*44.5)
	m.ai_tick+=6
	m.refresh_open_box_runs()
	check(m.open_box_runs.size()==3 and m.open_box_runs.has(far),"available opposite winger fills distinct far-post lane")
	far.position=far_old
	m.ai_tick+=6
	m.refresh_open_box_runs()
	check(m.open_box_runs.size()==2,"unreachable far runner leaves two viable options")
	# Close the lane with a real opposing body. The pass must not be offered.
	var blocker:CharacterBody3D=m.players[(1-team)*11+2]
	var old_pos:=blocker.position
	blocker.position=low.position+Vector3(flank*0.50,0,0)
	check(not m.try_open_play_cutback(passer,side) and m.pending_kick.is_empty(),"marked receiver rejects cutback")
	blocker.position=old_pos
	var attempts:int=m.match_passes[team]
	var contacts:int=passer.anim_bridge.contacts
	check(m.try_open_play_cutback(passer,side) and not m.pending_kick.is_empty(),"ground cutback selected")
	if m.pending_kick.is_empty(): return
	check(m.pending_kick.receiver==low and m.pending_kick.ground and not m.pending_kick.cross,"chooses deeper genuine receiver instead of near post")
	for i in 5:
		await physics_frame
		m.advance_kick_windup()
	await physics_frame
	check(m.carrier==null and m.intended_receiver==low and m.ground_pass_active and m.match_passes[team]==attempts+1 and passer.anim_bridge.contacts==contacts+1,"real timed boot contact, no phantom possession")
	var target:Vector3=m.route_receive_target
	var gap:=INF
	var completed:int=m.match_pass_completed[team]
	low.facing=Vector3(flank,0,0)
	low.rig.rotation.y=-PI/2*flank
	for i in 240:
		await physics_frame
		gap=minf(gap,m.flat(m.ball.position-target).length())
		m.prepare_arriving_receiver(low)
		m.update_carrier(1.0/60.0)
		if m.carrier!=null: break
	check(gap<1.18 and m.ball.position.y<0.28,"rigid body rolls into actual boot reach")
	check(m.carrier==low and m.match_pass_completed[team]==completed+1,"normal physics reception counts actual completed cutback")
	m.refresh_open_box_runs()
	check(m.open_box_runs.is_empty(),"runs cleared on release")
	print("OPEN_PLAY_REAL team=",team," cutback_target=",target," closest=",gap)

func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	check(Pose.arrival_readiness(Vector3.ZERO,Vector3(0,0.12,2.0),Vector3(0,0,-12.0),Vector3.ZERO)>0.3,"approaching pass prepares pose")
	check(Pose.arrival_readiness(Vector3.ZERO,Vector3(0,0.12,2.0),Vector3(0,0,12.0),Vector3.ZERO)==0.0,"departing ball does not trigger false pose")
	check(Pose.arrival_readiness(Vector3.ZERO,Vector3(2,0.12,2.0),Vector3(0,0,-12.0),Vector3.ZERO)==0.0,"missed lane does not trigger pose")
	check(Pose.arrival_readiness(Vector3.ZERO,Vector3(0,1.5,2.0),Vector3(0,2,-12.0),Vector3.ZERO)==0.0,"ascending ball does not trigger premature trap")
	await scenario(0,1.0)
	await scenario(1,-1.0)
	check(checks==28,"all scenario assertions executed")
	m.queue_free()
	await process_frame
	print("OPEN_PLAY_ATTACK_110 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
