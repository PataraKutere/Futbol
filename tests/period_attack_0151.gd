extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Preferences=preload("res://scripts/control_preferences.gd")
const Football=preload("res://scripts/football.gd")
const DT:=1.0/60.0
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PERIOD_ATTACK ",label)
	else:
		failures+=1
		push_error("FAIL PERIOD_ATTACK "+label)
func arrange(m:Node3D,z:float,x:float=0.0)->void:
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-29.0 if i%2==0 else 29.0,0.02,(-1.0 if i%3==0 else 1.0)*20.0)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.clear_tackle()
		p.header_time=0.0
		p.header_lock=0.0
	m.finished=false
	m.restart=""
	m.period_attack_side=-1
	m.period_attack_deadline=0.0
	m.controls.clear_input()
	m.reset_ball(Vector3(x,0.12,z-0.60))
	m.ball.freeze=false
	m.user.position=Vector3(x,0.02,z)
	m.user.facing=Vector3.FORWARD
	m.user.rig.rotation.y=0.0
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=1.0
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.last_touch=0
	m.flagged.clear()
	m.set_piece_runs.clear()
func actual_goal_after_expiry(m:Node3D,second_half:bool)->void:
	arrange(m,-47.0)
	m.half=second_half
	var regulation_end:float=m.period_limit()
	m.clock=regulation_end-DT*0.5
	var before_shots:int=m.match_shots[0]
	var before_goal:int=m.score[0]
	# Production timed input starts a real windup immediately before the whistle.
	m.queue_user_kick("ŞUT",Vector3.FORWARD,0.25)
	check(not m.pending_kick.is_empty() and m.pending_kick.actor==m.user,"real shot windup pending before "+("90" if second_half else "45"))
	m._physics_process(DT)
	check(m.period_attack_side==0 and not m.finished and m.half==second_half and m.restart=="","dangerous live attack continues after regulation")
	check(m.match_clock_text().begins_with("90+" if second_half else "45+"),"score clock identifies added attack time")
	check(absf(m.period_attack_deadline-regulation_end-m.period_attack_cap())<0.001,"one fixed scaled deadline, not renewable")
	for i in range(120):
		await physics_frame
		m._physics_process(DT)
		if m.finished or m.half!=second_half: break
	print("PERIOD_ACTUAL half=",second_half," clock=",m.clock," regulation_end=",regulation_end," added=",m.clock-regulation_end," shot_delta=",m.match_shots[0]-before_shots," score_delta=",m.score[0]-before_goal)
	check(m.match_shots[0]==before_shots+1 and m.score[0]==before_goal+1,"pending kick contacts after threshold and physical goal counted exactly once")
	check(m.finished if second_half else m.half and m.restart=="Santra" and m.taker.team==1,"correct terminal whistle or second-half kickoff after goal")
	check(m.period_attack_side==-1 and m.ball.freeze,"period extension cleared and no stale attack plays")
	check(m.clock>regulation_end and m.clock<=regulation_end+m.period_attack_cap()+DT,"actual extra play strictly bounded")
	if second_half:
		var clock_before:float=m.clock
		var score_before:Array=m.score.duplicate()
		m._physics_process(DT)
		check(m.clock==clock_before and m.score==score_before and m.ball.freeze,"finished match cannot score twice or restart")
	else:
		check(absf(m.first_half_added_seconds-(m.clock-regulation_end))<0.001 and absf(m.period_limit()-(m.match_duration_seconds+m.first_half_added_seconds))<0.001,"full second half is preserved after first-half added play")

func run()->void:
	var previous_minutes:=Preferences.get_match_minutes()
	Preferences.set_match_minutes(4)
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(4): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	await actual_goal_after_expiry(m,false)
	var added_first:float=m.first_half_added_seconds
	arrange(m,0.0)
	m.half=true
	m.clock=float(m.match_duration_seconds)-DT*0.25
	m._physics_process(DT)
	check(not m.finished and m.period_attack_side==-1 and m.clock<m.period_limit(),"first-half added time never shortens second-half regulation")
	check(m.first_half_added_seconds==added_first,"first-half offset survives second half")
	await actual_goal_after_expiry(m,true)

	# Existing normal neutral expiry remains immediate.
	arrange(m,-2.0)
	m.half=false
	m.first_half_added_seconds=0.0
	m.clock=m.period_limit()-DT*0.5
	m._physics_process(DT)
	check(m.half and m.restart=="Santra" and m.period_attack_side==-1,"no automatic extra time for harmless midfield possession")

	# Actual loose ball near opponent boot is physically collected, which
	# ends our attack rather than starting an opponent counter in extra time.
	arrange(m,-35.0)
	m.half=true
	m.first_half_added_seconds=0.0
	m.clock=m.period_limit()-DT*0.5
	m._physics_process(DT)
	check(m.period_attack_side==0,"attacking possession enters full-time continuation")
	m.carrier=null
	m.ball.position=Vector3(0,0.12,-35.0)
	m.ball.linear_velocity=Vector3.ZERO
	m.user.position=Vector3(0,0.02,-34.1)
	var defender:CharacterBody3D=m.players[13]
	defender.position=Vector3(0,0.02,-35.02)
	defender.velocity=Vector3.ZERO
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.pass_awaited=false
	m.intended_receiver=null
	m.release_player=null
	m._physics_process(DT)
	check(m.finished and m.carrier==defender and m.ball.freeze,"real defender collection ends extension before a counterattack")

	# A physical touchline crossing ends first-half added time after the
	# correct last-touch restart was classified, with no extra throw execution.
	arrange(m,-41.0,31.8)
	m.half=false
	m.first_half_added_seconds=0.0
	m.clock=m.period_limit()-DT*0.5
	m._physics_process(DT)
	check(m.period_attack_side==0,"dangerous wing position has a real added-time opportunity")
	var throws_before:int=m.diagnostic_counts.throw_awarded[1]
	m.carrier=null
	m.ball.position=Vector3(33.7,0.12,-41.0)
	m.ball.linear_velocity=Vector3.ZERO
	m.ball.strike(Vector3.RIGHT,12.0,0.0)
	m.last_touch=0
	for i in range(12):
		await physics_frame
		m._physics_process(DT)
		if m.half: break
	check(m.half and m.restart=="Santra" and m.diagnostic_counts.throw_awarded[1]==throws_before+1,"physical out classified once, then immediate next-period kickoff")
	check(m.period_attack_side==-1 and m.taker.team==1,"no extra-time throw or recycled attack")

	for seconds in [240,360,480]:
		arrange(m,-35.0)
		m.match_duration_seconds=seconds
		m.half=true
		m.first_half_added_seconds=0.0
		m.clock=m.period_limit()-DT*0.5
		m._physics_process(DT)
		var cap:float=6.0*float(seconds)/240.0
		check(m.period_attack_side==0 and is_equal_approx(m.period_attack_cap(),cap),"bounded active attack cap scales for "+str(seconds)+" seconds")
		var deadline:float=m.period_attack_deadline
		m.clock=deadline-DT*0.5
		var before_shots:int=m.match_shots[0]
		m._physics_process(DT)
		check(m.finished and m.ball.freeze and m.clock<=deadline+DT and m.match_shots[0]==before_shots,"unchanged dribble at deadline cannot earn another attack "+str(seconds))
	m.queue_free()
	await process_frame

	# Actual career suspension during an active extension; the optional
	# period state must survive disk reload and not grant a fresh cap.
	var previous_path:=Career.save_path
	Career.save_path="user://period_attack_test_career.json"
	Career.current=Career.fresh()
	Career.current.club="marmara"
	Career.session={"kind":"trial","club":"marmara","serial":1}
	Profile.current=Profile.defaults()
	var career=load("res://main.tscn").instantiate()
	root.add_child(career)
	await physics_frame
	career.set_physics_process(false)
	arrange(career,-37.0)
	career.half=true
	career.first_half_added_seconds=1.25
	career.clock=career.period_limit()-DT*0.5
	career._physics_process(DT)
	check(career.period_attack_side==0,"resumable career genuinely enters extension")
	var snapshot:Dictionary=career.match_resume_snapshot()
	var saved_deadline:float=career.period_attack_deadline
	check(snapshot.has("period_clock") and snapshot.period_clock.first_half_added==1.25 and snapshot.period_clock.side==0,"optional period clock stores first-half offset and attacking side")
	Career.session["resume"]=snapshot
	check(Career.save_resume(),"career suspension writes optional period state to disk")
	career.queue_free()
	await process_frame
	Career.session={}
	Career.load_resume()
	var resumed=load("res://main.tscn").instantiate()
	root.add_child(resumed)
	await physics_frame
	resumed.set_physics_process(false)
	check(resumed.period_attack_side==0 and resumed.first_half_added_seconds==1.25 and is_equal_approx(resumed.period_attack_deadline,saved_deadline),"real resume preserves same attacking team and deadline without additional allowance")
	resumed.clock=saved_deadline-DT*0.5
	resumed._physics_process(DT)
	check(resumed.finished and resumed.period_attack_side==-1,"resumed attack ends at original hard cap")
	resumed.queue_free()
	await process_frame
	Career.clear_resume()
	Career.save_path=previous_path
	Career.session={}
	Career.current={}
	Profile.current={}
	Preferences.set_match_minutes(previous_minutes)
	print("PERIOD_ATTACK_0151 ",checks-failures,"/",checks)
	quit(1 if failures else 0)
