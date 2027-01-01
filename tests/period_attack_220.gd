extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("PERIOD_ATTACK_220 "+label)
func arrange(team:int,at:Vector3,second:bool,seconds:int=240)->CharacterBody3D:
	m.reset_match_discipline()
	for i in m.players.size():
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-28.0 if i%2==0 else 28.0,0.02,(-1.0 if i%3==0 else 1.0)*15.0)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.clear_tackle()
		p.header_time=0.0
	m.finished=false
	m.on_field=true
	m.restart=""
	m.period_reset_attack()
	m.first_half_added_seconds=0.0
	m.half=second
	m.match_duration_seconds=seconds
	m.clock=m.period_limit()-DT*0.5
	m.controls.clear_input()
	var p:CharacterBody3D=m.user if team==0 else m.players[11]
	p.position=at
	p.facing=Vector3.FORWARD if team==0 else Vector3.BACK
	p.rig.rotation.y=0.0 if team==0 else PI
	m.reset_ball(at+p.facing*0.55+Vector3.UP*0.1)
	m.ball.freeze=false
	m.carrier=p
	m.held_by=p
	m.held_time=0.2
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.last_touch=team
	m.flagged.clear()
	m.active_shot.clear()
	m.shot_summary.clear()
	return p
func stick(world:Vector3,id:int=75)->void:
	var home:Vector2=m.controls.analog_center()
	var axis:=Vector2(world.dot(m.controls.camera_pitch_axis(Vector2.RIGHT)),world.dot(m.controls.camera_pitch_axis(Vector2.DOWN)))
	var touch:=InputEventScreenTouch.new()
	touch.index=id
	touch.position=home
	touch.pressed=true
	root.push_input(touch,true)
	var drag:=InputEventScreenDrag.new()
	drag.index=id
	drag.position=home+axis*70
	root.push_input(drag,true)
func release_stick(id:int=75)->void:
	var touch:=InputEventScreenTouch.new()
	touch.index=id
	touch.position=m.controls.analog_center()
	touch.pressed=false
	root.push_input(touch,true)
func tick()->void:
	await physics_frame
	m._physics_process(DT)
func progressive_case(second:bool)->void:
	var p:=arrange(0,Vector3(3,0.02,-20),second,360)
	p.velocity=Vector3.FORWARD*4.0
	m.ball.linear_velocity=p.velocity
	stick(Vector3.FORWARD)
	var before:Vector3=p.position
	m._physics_process(DT)
	check(m.period_attack_side==0 and m.half==second and not m.finished,"real accelerating attack outside static old zone survives expiry")
	check(m.match_clock_text().begins_with("90+" if second else "45+"),"visible clock reports added attacking time")
	for i in 18: await tick()
	check(m.half==second and not m.finished and p.position.z<before.z-0.6,"same-team actual run continues, no new period")
	release_stick()
	# Retreat from an attacking-third safe phase: the actual controller
	# reverses and the fixed continuation deadline must not renew.
	stick(Vector3.BACK,76)
	var started:float=m.clock
	for i in 120:
		await tick()
		if m.finished or m.half!=second: break
	check(m.finished if second else m.half,"attack ends when retreat abandons threat")
	check(m.clock-started<2.0,"safe phase ends promptly instead of exhausting 9s cap")
	release_stick(76)
func cross_case()->void:
	var p:=arrange(0,Vector3(26,0.02,-27),true,240)
	var receiver:CharacterBody3D=m.players[2]
	receiver.position=Vector3(3,0.02,-43)
	m.players[19].position=Vector3(6,0.02,-50)
	m.players[18].position=Vector3(-6,0.02,-50)
	var previous:int=m.match_passes[0]
	check(m.schedule_kick(p,receiver.position,23.0,7.0,0.0,"pass",receiver,true),"real pending cross in wide area below old 34m gate")
	m._physics_process(DT)
	check(m.period_attack_side==0 and not m.finished,"credible pending cross receives continuation")
	for i in 18:
		await tick()
		if m.match_passes[0]>previous: break
	check(m.match_passes[0]==previous+1 and not m.finished and m.carrier==null,"cross really releases during additional time")
	check(m.period_attack_deadline<=m.period_limit()+m.period_attack_cap()+0.001,"cross cannot renew fixed deadline")
	var release:Vector3=m.ball.position
	for i in 18:
		await tick()
		if m.finished: break
	check(not m.finished and m.ball.position.distance_to(release)>3.0,"actual cross flight continues rather than only its release tick")
func safe_backpass_case()->void:
	var p:=arrange(0,Vector3(26,0.02,-35),true)
	var mate:CharacterBody3D=m.players[2]
	mate.position=Vector3(7,0.02,-12)
	check(m.kick(p,mate.position,17.0,0.0,0.0,"pass",mate,false,true),"actual deliberate recycling pass")
	m._physics_process(DT)
	check(m.finished and m.period_attack_side==-1,"safe backpass towards midfield cannot become a last attack")
func ai_shot_case()->void:
	var p:=arrange(1,Vector3(1.3,0.02,28),true,480)
	var previous:int=m.match_shots[1]
	var old_score:int=m.score[1]
	check(m.kick(p,Vector3(0,0,52.5),24.0,0.75,0.0,"shot"),"actual away team goalward shot before whistle")
	m._physics_process(DT)
	check(m.period_attack_side==1 and not m.finished,"away AI shot in flight receives same continuation")
	for i in 150:
		await tick()
		if m.finished: break
	check(m.finished and m.match_shots[1]==previous+1 and m.score[1]<=old_score+1,"one real AI shot resolves before final whistle")
func penalty_case(second:bool,team:int)->void:
	var p:=arrange(team,Vector3(0,0.02,-41.5 if team==0 else 41.5),second,240)
	m.clock=m.period_limit()+DT
	var prev:int=m.match_shots[team]
	var goals:int=m.score[team]
	# Actual referee foul entry point at penalty-area contact spot. This
	# generates the ordinary restart; the period layer must not invent one.
	m.foul(p)
	check(m.restart=="Penaltı","actual foul awards penalty before period whistle")
	m._physics_process(DT)
	check(m.period_penalty_team==team and not m.finished and m.half==second and m.restart=="Penaltı","awarded penalty survives regulation")
	var snap:Dictionary=m.match_resume_snapshot()
	check(snap.period_clock.penalty_team==team and snap.period_clock.penalty_wait>0,"optional penalty waiting state is retained")
	# User can choose a real touch; AI uses standard restart. If no user
	# input is supplied the existing fallback must still be bounded.
	if team==0:
		m.wait_time=0
		m.controls.append_touch_action("ŞUT",0,"NORMAL",0.5)
	for i in 420:
		await tick()
		if m.finished or m.half!=second: break
	check(m.match_shots[team]==prev+1,"only one real penalty strike before whistle")
	check(m.finished if second else m.half and m.restart=="Santra","penalty outcome completes the original period")
	check(m.score[team]>=goals and m.score[team]<=goals+1 and m.period_penalty_team==-1 and m.ball.freeze,"no rebound attack, duplicate score or stale penalty state")
	print("PERIOD_PENALTY team=",team," second=",second," score_delta=",m.score[team]-goals," shot_delta=",m.match_shots[team]-prev)
func advantage_case()->void:
	var p:=arrange(0,Vector3(0,0.02,-30),true,240)
	p.velocity=Vector3.FORWARD*4.1
	var defender:CharacterBody3D=m.players[13]
	defender.position=p.position+Vector3(0.85,0,0.25)
	m.foul(p,defender,"unclassified",true,false)
	check(not m.pending_advantage.is_empty(),"ordinary referee awards advantage to progressive player")
	m._physics_process(DT)
	check(m.period_attack_side==0 and not m.finished,"expiry respects active advantage")
	m.carrier=defender
	m.ball.position=defender.position+Vector3.UP*0.1
	m._physics_process(DT)
	check(m.finished and m.pending_advantage.is_empty() and m.restart=="Serbest vuruş","failed advantage recalled before final whistle, no extra free kick")
func resume_penalty_case()->void:
	var prior_path:=Career.save_path
	Career.save_path="user://period220_penalty_resume.json"
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.session={"kind":"trial","club":"marmara","serial":1}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	var p:=arrange(1,Vector3(0,0.02,41.5),true,360)
	m.clock=m.period_limit()+DT
	m.foul(p)
	await tick()
	var remaining:float=m.period_penalty_wait
	Career.session["resume"]=m.match_resume_snapshot()
	check(Career.save_resume(),"expiry penalty waiting state writes actual career save")
	m.queue_free()
	await process_frame
	Career.session={}
	Career.load_resume()
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	check(m.period_penalty_team==1 and m.restart=="Penaltı" and is_equal_approx(m.period_penalty_wait,remaining),"reloaded penalty does not restart the waiting budget")
	for i in 150:
		await tick()
		if m.period_penalty_flight_deadline>0.0 or m.finished: break
	check(not m.finished and m.period_penalty_flight_deadline>0.0 and not m.active_shot.is_empty(),"resumed waiting penalty completes a real initial kick")
	var deadline:float=m.period_penalty_flight_deadline
	var serial:int=m.active_shot.get("serial",-1)
	Career.session["resume"]=m.match_resume_snapshot()
	check(Career.save_resume(),"already struck penalty writes actual flight snapshot")
	m.queue_free()
	await process_frame
	Career.session={}
	Career.load_resume()
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	check(m.period_penalty_team==1 and is_equal_approx(m.period_penalty_flight_deadline,deadline) and int(m.active_shot.get("serial",-1))==serial,"reloaded live penalty retains original shot and flight deadline")
	var prior:int=m.match_shots[1]
	for i in 250:
		await tick()
		if m.finished: break
	check(m.finished and m.clock<=deadline+DT and m.match_shots[1]==prior,"reloaded flight ends without an additional penalty kick")
	m.queue_free()
	await process_frame
	Career.clear_resume()
	Career.save_path=prior_path
	Career.current={}
	Career.session={}
func run()->void:
	Career.session={}
	Profile.current=Profile.defaults()
	root.size=Vector2i(1280,576)
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	await progressive_case(false)
	await progressive_case(true)
	await cross_case()
	safe_backpass_case()
	await ai_shot_case()
	await penalty_case(false,0)
	await penalty_case(true,1)
	advantage_case()
	m.queue_free()
	await process_frame
	await resume_penalty_case()
	print("PERIOD_ATTACK_220 ",checks-failures,"/",checks)
	quit(failures)
