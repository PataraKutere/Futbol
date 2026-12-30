extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Football=preload("res://scripts/football.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS GOAL_REACTION ",label)
	else:
		failures+=1
		push_error("FAIL GOAL_REACTION "+label)

func arrange(m:Node3D,p:CharacterBody3D,speed:float)->Array:
	for i in m.players.size():
		var q:CharacterBody3D=m.players[i]
		q.position=Vector3(-24.0 if i%2==0 else 24.0,0.0,i*1.1)
		q.velocity=Vector3.ZERO
		q.clear_tackle()
	m.restart=""
	m.finished=false
	m.cooldown=0
	m.touch_delay=0
	m.controls.clear_input()
	var dir:=Vector3.FORWARD if p.team==0 else Vector3.BACK
	p.position=Vector3(0,0,dir.z*47.0)
	p.facing=dir
	p.velocity=dir*speed
	var friends:Array=[]
	for q in m.players:
		if q.team==p.team and q!=p and not q.is_keeper: friends.append(q)
	friends[0].position=p.position+Vector3(1.8,0,0.3)
	friends[1].position=p.position+Vector3(-3.2,0,1.0)
	friends[2].position=p.position+Vector3(5.0,0,1.0)
	m.reset_ball(p.position+dir*0.63+Vector3.UP*0.14)
	m.ball.freeze=false
	m.cooldown=0.0
	m.carrier=p
	m.camera.position=p.position+Vector3(0,5,-dir.z*8.0)
	m.camera.look_at(p.position+Vector3.UP)
	return friends

func actual_goal(m:Node3D,p:CharacterBody3D)->bool:
	var initial_goal:int=m.score[p.team]
	var dir:=Vector3.FORWARD if p.team==0 else Vector3.BACK
	if not m.kick(p,Vector3(0,0,dir.z*53.0),22.0,0.0,0.0,"shot"):
		return false
	for i in 45:
		await physics_frame
		if absf(m.ball.position.z)>52.5+Football.RADIUS:
			m._physics_process(DT)
			return m.score[p.team]==initial_goal+1 and m.restart=="Santra" and m.ball.freeze
	return false

func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	var p:CharacterBody3D=m.user
	var friends:Array=arrange(m,p,5.0)
	var origin:Vector3=p.position
	var count_before:int=m.goal_reaction_count
	check(await actual_goal(m,p),"real shot impulse crosses the line and awards one goal")
	check(m.goal_reaction_count==count_before+1 and m.goal_reaction_members.has(p) and m.goal_reaction_remaining>0.0,"authoritative goal invokes one real reaction")
	check(p.celebration_style=="knee_slide","running scorer selects knee slide")
	check(m.goal_reaction_members.size()==3 and m.goal_reaction_members.has(friends[0]) and m.goal_reaction_members.has(friends[1]) and not m.goal_reaction_members.has(friends[2]),"only two actual nearest teammates react")
	check(friends[0].celebration_style=="team_response" and friends[1].celebration_style=="team_response","teammates get distinct skeletal reaction")
	check(p.position!=origin and p.rig.global_position.distance_to(origin)<0.02,"actual kickoff body position remains authoritative but rig starts at goal origin")
	check(m.wait_time==1.35 and m.taker.team==1 and m.score[0]==1,"existing kickoff conditions unchanged")
	check(m.sounds.goal_swell_remaining>0 and m.sounds.voices.cheer.max_polyphony==1 and not m.sounds.voices.cheer.stream.loop,"real goal starts existing bounded one-shot cheer")
	check(m.goal_camera_active,"visible scorer gets a bounded camera correction")
	var initial_rig_y:float=p.rig.position.y
	var initial_bone:Quaternion=p.athlete_skeleton.get_bone_pose_rotation(p.joint_bones[1])
	var body:Vector3=p.position
	var velocity:Vector3=p.velocity
	var stamina:float=p.stamina
	var phase:float=p.phase
	var time:float=m.clock
	for i in 24: m._physics_process(DT)
	check(p.rig.position.y<initial_rig_y-0.35 and p.knees[0].rotation.x< -1.0,"short knee-slide lowers weighted rig and bends actual knees")
	check(not p.athlete_skeleton.get_bone_pose_rotation(p.joint_bones[1]).is_equal_approx(initial_bone),"real skeleton bone pose changes")
	check(p.position==body and p.velocity==velocity and p.stamina==stamina and p.phase==phase and m.clock==time,"presentation doesn't advance physics, stamina, contact phase or stoppage clock")
	check(m.camera.global_transform.is_finite() and m.ball.freeze and m.wait_time>0,"camera and restart remain valid")
	for i in 33: m._physics_process(DT)
	check(p.celebration_style=="" and m.goal_reaction_members.is_empty() and absf(p.rig.position.x)<0.001 and absf(p.rig.position.z)<0.001,"reaction naturally restores kickoff rig before kick")
	check(m.wait_time>0 and m.ball.freeze,"reaction never lengthens or consumes kickoff")
	for i in 30: m._physics_process(DT)
	check(m.restart=="" and not m.ball.freeze and m.goal_reaction_members.is_empty(),"existing kickoff actually executes after celebration")
	friends=arrange(m,p,0.0)
	check(await actual_goal(m,p),"second actual stationary shot scores")
	check(p.celebration_style=="arms_wide","stationary scorer receives arms-wide pose")
	for i in 18: m._physics_process(DT)
	check(absf(p.arms[0].rotation.z)>1.0 and absf(p.arms[1].rotation.z)>1.0,"weighted arms open in celebration")
	m.stop_play("Serbest vuruş",1,Vector3(1,0.12,2))
	check(m.goal_reaction_members.is_empty() and p.celebration_style=="" and absf(p.rig.position.x)<0.001 and absf(p.rig.position.z)<0.001 and m.sounds.goal_swell_remaining==0.0,"different whistle interrupts pose and swell immediately")
	var prior:int=m.goal_reaction_count
	arrange(m,p,0)
	m.ball.position=Vector3(8,0.14,-52.2)
	m.ball.strike(Vector3.FORWARD,14,0.0)
	for i in 24:
		await physics_frame
		if absf(m.ball.position.z)>52.5+Football.RADIUS:
			m._physics_process(DT)
			break
	check(m.goal_reaction_count==prior and m.goal_reaction_members.is_empty() and m.restart!="Santra","ordinary goal-line miss never fabricates a celebration")
	m.free()
	await process_frame
	print("GOAL_REACTION ",checks-failures,"/",checks," passed")
	quit(0 if failures==0 else 1)
