extends SceneTree
const TeamAI=preload("res://scripts/team_tactical_ai.gd")
const Evolution=preload("res://scripts/match_tactical_evolution.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0

func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS TACTICAL_250 ",label)
	else:
		failures+=1
		push_error("FAIL TACTICAL_250 "+label)

func pass_fixture()->Array:
	m.reset_ball(Vector3(0,0.12,0))
	m.restart=""
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.request=0.0
	m.flagged.clear()
	m.formation_evolution_enabled=true
	m.tactic_profiles.assign(["SHORT_PASS","BALANCED"])
	for i in m.players.size():
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(29.0 if i%2==0 else -29.0,0.02,42.0 if p.team==0 else -48.0)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.slide_time=0
		p.slide_recovery=0
		p.facing=Vector3.FORWARD if p.team==0 else Vector3.BACK
	var passer:CharacterBody3D=m.players[3]
	var runner:CharacterBody3D=m.players[1]
	passer.position=Vector3(0,0.02,0.60)
	runner.position=Vector3(0,0.02,-14)
	runner.velocity=Vector3.FORWARD*4.0
	m.carrier=passer
	m.held_by=passer
	m.held_time=1.0
	m.ai_previous_carrier=passer
	m.ai_targets.clear()
	m.ai_targets[m.players.find(runner)]=Vector3(0,0,-16)
	return [passer,runner]

func phase_fixture(minute:float,margin:int,fitness:float)->void:
	m.reset_ball(Vector3(0,0.12,-10.65))
	m.restart=""
	m.ball.freeze=true
	m.formation_evolution_enabled=true
	m.formation_evolution.assign([Evolution.new(),Evolution.new()])
	m.tactic_profiles.assign(["SHORT_PASS","COUNTER"])
	m.score.assign([maxi(0,margin),maxi(0,-margin)])
	m.half=true
	m.first_half_added_seconds=0.0
	m.clock=float(m.match_duration_seconds)*minute/90.0
	m.cooldown=10.0
	m.request=0.0
	m.ai_targets.clear()
	m.tactical_plan_tick=-100
	m.goal_side_plan.clear()
	for p in m.players:
		p.position=p.home+Vector3.UP*0.02
		p.velocity=Vector3.ZERO
		p.stamina=fitness if p.team==0 else 1.0
		p.slide_time=0
		p.slide_recovery=0
	m.user.position=Vector3(0,0.02,-10)
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=1.0
	m.refresh_tactical_fitness(true)

func run()->void:
	var p:=Evolution.new()
	check(p.update(10,"SHORT_PASS","PRESS",-1,80.0,0.8) and p.phase==Evolution.CHASING,"ordinary late deficit remains measured chase")
	check(not p.update(40,"SHORT_PASS","PRESS",-1,85.0,0.8) and p.phase==Evolution.CHASING,"fresh final push waits for confirmation")
	check(p.update(130,"SHORT_PASS","PRESS",-1,85.2,0.8) and p.phase==Evolution.FINAL_PUSH,"sustained last-five-minute deficit finally commits midfield")
	check(not p.update(160,"SHORT_PASS","PRESS",-1,86.0,0.50) and p.phase==Evolution.FINAL_PUSH,"fitness hysteresis prevents threshold flip")
	check(p.update(161,"SHORT_PASS","PRESS",1,86.0,0.50) and p.phase==Evolution.PROTECT,"real score swing immediately abandons final push")
	check(Evolution.desired("SHORT_PASS","PRESS",-1,87.0,0.35)==Evolution.TIRED_CHASE,"exhausted side never commits fresh final push")
	check(Evolution.attack_delta(Vector3(0,0,30),Vector3(0,0,-12),-1.0,Evolution.FINAL_PUSH)==0.0,"central rest defence protected in endgame")
	check(TeamAI.running_outlet_bonus(Vector3.FORWARD*4,Vector3.FORWARD*2,-1.0,0.1,4.0,0.3,1.0)>0.0,"actual safe forward runner receives preference")
	check(TeamAI.running_outlet_bonus(Vector3.FORWARD*4,Vector3.FORWARD*2,-1.0,0.6,4.0,0.3)==0.0 and TeamAI.running_outlet_bonus(Vector3.FORWARD*4,Vector3.FORWARD*2,-1.0,0.1,4.0,-0.1)==0.0 and TeamAI.running_outlet_bonus(Vector3.FORWARD*4,Vector3.BACK*2,-1.0,0.1,4.0,0.3)==0.0,"blocked/unreachable/behind runner gets no bonus")
	var saved_profile:=Profile.current.duplicate(true)
	var saved_career:=Career.current.duplicate(true)
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	var pair:=pass_fixture()
	var passer:CharacterBody3D=pair[0]
	var runner:CharacterBody3D=pair[1]
	await physics_frame
	var bounded:Vector3=m.ground_pass_aim(passer,runner)
	m.formation_evolution_enabled=false
	var extrapolated:Vector3=m.ground_pass_aim(passer,runner)
	check(absf(bounded.z+16.0)<0.04 and extrapolated.z<bounded.z-1.0,"live AI lead stops at known terminal waypoint, legacy extrapolation would overshoot")
	m.formation_evolution_enabled=true
	m.ai_targets[m.players.find(runner)]=Vector3(7,0,-14)
	check(Vector3(m.ground_pass_aim(passer,runner)).distance_to(extrapolated)<0.001,"incompatible waypoint cannot bend actual runner movement")
	m.ai_targets[m.players.find(runner)]=Vector3(0,0,-16)
	m.ai_previous_carrier=null
	check(Vector3(m.ground_pass_aim(passer,runner)).distance_to(extrapolated)<0.001,"old carrier waypoint ignored")
	m.ai_previous_carrier=passer
	check(m.running_outlet_bonus(passer,m.user,Vector3(0,0,-14),0.1,5.0,0.2,{})==0.0,"manual player cannot be selected by run bonus")
	m.distribute(passer,-1.0)
	check(not m.pending_kick.is_empty() and m.pending_kick.receiver==runner and absf(Vector3(m.pending_kick.target).z+16.0)<0.05,"real AI distribution chooses physical runner and bounded target")
	for i in range(8): m.advance_kick_windup()
	check(m.carrier==null and m.intended_receiver==runner and m.ground_pass_active,"normal kick windup releases actual pass")
	var actual_received:=false
	for i in range(180):
		await physics_frame
		var before:Vector3=m.ball.position
		m.update_carrier(DT)
		if m.carrier==runner:
			actual_received=true
			check(m.ball.position.is_equal_approx(before),"actual reception does not teleport ball")
			break
		runner.drive((m.intended_receive_target(runner)-runner.position).normalized(),true,DT)
	check(actual_received,"runner physically receives bounded pass")
	phase_fixture(87.0,-1,0.85)
	await physics_frame
	m.team_step(DT)
	var mid:CharacterBody3D=m.players[3]
	var back:CharacterBody3D=m.players[7]
	var final_mid:Vector3=m.ai_targets[m.players.find(mid)]
	var final_back:Vector3=m.ai_targets[m.players.find(back)]
	check(m.formation_evolution[0].phase==Evolution.FINAL_PUSH,"late fresh real match enters final push")
	check(m.formation_evolution[1].phase==Evolution.PROTECT,"opposing leading side simultaneously protects score")
	var mid_start:Vector3=mid.position
	for i in range(18):
		await physics_frame
		m.clock+=DT
		m.team_step(DT)
	check(mid.position.distance_to(mid_start)>0.15 and (mid.position-mid_start).dot(final_mid-mid_start)>0.0,"final push drives actual midfielder toward advanced target")
	phase_fixture(80.0,-1,0.85)
	await physics_frame
	m.team_step(DT)
	var earlier_mid:Vector3=m.ai_targets[m.players.find(mid)]
	var earlier_back:Vector3=m.ai_targets[m.players.find(back)]
	print("TACTICAL_250 actual final=",final_mid," earlier=",earlier_mid," final_back=",final_back," earlier_back=",earlier_back)
	check(final_mid.z<earlier_mid.z-0.3,"final push creates more advanced real midfielder run")
	check(final_back.distance_to(earlier_back)<0.01,"last-minute plan does not compromise central rest defender")
	phase_fixture(87.0,-1,0.32)
	await physics_frame
	m.team_step(DT)
	check(m.formation_evolution[0].phase==Evolution.TIRED_CHASE,"real exhausted team avoids fresh final push")
	check(Career.current==saved_career,"match tactics do not alter career records")
	m.queue_free()
	await process_frame
	Career.current=saved_career
	Profile.current=saved_profile
	Career.session={}
	print("TACTICAL_RUN_ENDGAME_250 ",checks-failures,"/",checks)
	quit(failures)
