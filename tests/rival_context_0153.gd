extends SceneTree
const TeamAI=preload("res://scripts/team_tactical_ai.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error("RIVAL_CONTEXT "+label)
func setup_context(style:String,margin:int,fitness:float,late:bool=true)->void:
	m.reset_ball(Vector3(0,0.12,2.0))
	m.restart=""
	m.ball.freeze=true
	m.tactic_profiles.assign(["BALANCED",style])
	m.clock=float(m.match_duration_seconds)*(0.90 if late else 0.25)
	m.half=late
	m.score.assign([maxi(0,-margin),maxi(0,margin)])
	m.cooldown=10.0
	m.request=0.0
	m.ai_targets.clear()
	m.tactical_plan_tick=-100
	m.goal_side_plan.clear()
	for p in m.players:
		p.position=p.home+Vector3.UP*0.02
		p.velocity=Vector3.ZERO
		p.stamina=fitness if p.team==1 else 1.0
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.tackle_cooldown=0.0
		p.clear_tackle()
	m.user.position=Vector3(0,0.02,2.4)
	m.user.velocity=Vector3.ZERO
	m.carrier=m.user
	m.held_by=m.user
	m.held_time=1.0
	m.refresh_tactical_fitness(true)
func defensive_shape(style:String,margin:int,fitness:float,late:bool=true)->Dictionary:
	setup_context(style,margin,fitness,late)
	var before:={}
	for p in m.players:
		if p.team==1 and not p.is_keeper: before[p]=p.position
	for _i in range(90):
		await physics_frame
		m.team_step(DT)
	var anchor_mean:=0.0
	var actual_mean:=0.0
	var moved:=0.0
	var count:=0
	for p in before:
		if p==m.tactical_presser or p==m.tactical_screen: continue
		var target:Vector3=m.ai_targets.get(m.players.find(p),p.position)
		anchor_mean+=target.z
		actual_mean+=p.position.z
		moved+=p.position.distance_to(before[p])
		count+=1
	var result:Dictionary={"style":style,"margin":margin,"fitness":fitness,"target_depth":anchor_mean/maxi(count,1),"actual_depth":actual_mean/maxi(count,1),"moved_m":moved/maxi(count,1),"screen":m.tactical_policy(1).screen}
	print("RIVAL_SHAPE ",JSON.stringify(result))
	return result

func attacking_shape(margin:int)->Dictionary:
	setup_context("BALANCED",0,1.0)
	m.tactic_profiles.assign(["SHORT_PASS","BALANCED"])
	m.score.assign([maxi(0,margin),maxi(0,-margin)])
	m.user.position=Vector3(0,0.02,-5.0)
	m.ball.position=Vector3(0,0.12,-5.65)
	m.carrier=m.user
	m.held_by=m.user
	m.refresh_tactical_fitness(true)
	for i in range(90):
		await physics_frame
		m.team_step(DT)
	var targets:=0.0
	var actual:=0.0
	var count:=0
	for p in m.players:
		if p==m.user or p.team!=0 or p.is_keeper or absf(p.home.z)>=27.0: continue
		var target:Vector3=m.ai_targets.get(m.players.find(p),p.position)
		targets-=target.z
		actual-=p.position.z
		count+=1
	var result:Dictionary={"margin":margin,"target_depth":targets/maxi(1,count),"actual_depth":actual/maxi(1,count)}
	print("RIVAL_ATTACK ",JSON.stringify(result))
	return result

func outlet_fixture(margin:int,pressured:bool,style:String="PRESS")->Array:
	m.reset_ball(Vector3(0,0.12,-4.65))
	m.restart=""
	m.ball.freeze=false
	m.tactic_profiles.assign([style,"BALANCED"])
	m.clock=float(m.match_duration_seconds)*0.9
	m.half=true
	m.score.assign([maxi(0,margin),maxi(0,-margin)])
	m.cooldown=0.0
	m.request=0.0
	m.contextual_outlet_tick=-100
	m.flagged.clear()
	for p in m.players:
		p.position=Vector3(29.0 if p.team==0 else -29.0,0.02,35.0 if p.team==0 else -43.0)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.clear_tackle()
	var passer:CharacterBody3D=m.players[1]
	var runner:CharacterBody3D=m.players[2]
	passer.position=Vector3(0,0.02,-4)
	passer.facing=Vector3.FORWARD
	runner.position=Vector3(-8.0,0.02,-16.0 if margin<0 else -5.0)
	runner.facing=Vector3.FORWARD
	if pressured: m.players[12].position=Vector3(2.3,0.02,-4)
	m.carrier=passer
	m.held_by=passer
	m.held_time=1.3
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.last_touch=0
	m.refresh_tactical_fitness(true)
	return [passer,runner]

func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	var press_shape:Dictionary=await defensive_shape("PRESS",0,1.0,false)
	var block_shape:Dictionary=await defensive_shape("COUNTER",0,1.0,false)
	check(press_shape.target_depth>block_shape.target_depth+2.0,"press and counter have meaningfully different real anchor targets")
	check(press_shape.actual_depth>block_shape.actual_depth+0.3,"real movement makes pressing line higher")
	var chase:Dictionary=await defensive_shape("PRESS",-1,1.0)
	var protect:Dictionary=await defensive_shape("PRESS",1,1.0)
	var tired:Dictionary=await defensive_shape("PRESS",-1,0.25)
	check(chase.target_depth>protect.target_depth+2.0 and chase.screen<protect.screen,"late trailing and leading contexts adjust real shape")
	check(chase.actual_depth>protect.actual_depth+0.3,"actual defending movements differ for chasing/protecting")
	check(tired.target_depth<chase.target_depth-1.0 and tired.screen>chase.screen,"gassed high press lowers line and retains screen")
	check(tired.moved_m>0.1 and chase.moved_m>0.1,"both are active moving footballers")
	var ahead_attack:Dictionary=await attacking_shape(1)
	var behind_attack:Dictionary=await attacking_shape(-1)
	check(behind_attack.target_depth>ahead_attack.target_depth+0.5,"chasing support lines make deeper legal runs")
	check(behind_attack.actual_depth>ahead_attack.actual_depth+0.05,"actual runners make deeper progress under chasing instruction")
	var pair:=outlet_fixture(-1,false)
	await physics_frame
	var passer:CharacterBody3D=pair[0]
	var runner:CharacterBody3D=pair[1]
	var policy:Dictionary=m.tactical_policy(0)
	check(m.try_contextual_outlet(passer,-1,policy),"late trailing build-up chooses reachable forward lane")
	check(m.pending_kick.receiver==runner and m.diagnostic_counts.ai_context_progressive[0]==0,"progressive decision schedules actual teammate and counts only release")
	for i in range(8): m.advance_kick_windup()
	check(m.intended_receiver==runner and m.diagnostic_counts.ai_context_progressive[0]==1,"trailing pass physically releases, real event recorded")
	for i in range(12): await physics_frame
	check(m.ball.linear_velocity.z< -0.5,"physical pass travels forward")
	var actual_received:=false
	for i in range(100):
		await physics_frame
		var previous:CharacterBody3D=m.carrier
		m.update_carrier(DT)
		m.record_control(previous)
		if m.carrier==runner:
			actual_received=true
			break
		m.cooldown=maxf(0.0,m.cooldown-DT)
		m.team_step(DT)
	check(actual_received,"eligible receiver physically meets contextual pass")
	pair=outlet_fixture(1,true,"SHORT_PASS")
	await physics_frame
	passer=pair[0]
	runner=pair[1]
	check(m.try_contextual_outlet(passer,-1,m.tactical_policy(0)),"leading side under actual pressure chooses safe recycle")
	check(m.pending_kick.receiver==runner,"safe outlet uses available teammate")
	for i in range(8): m.advance_kick_windup()
	check(m.intended_receiver==runner and m.diagnostic_counts.ai_context_recycle[0]==1,"protecting pass physically releases")
	pair=outlet_fixture(1,false,"SHORT_PASS")
	await physics_frame
	check(not m.try_contextual_outlet(pair[0],-1,m.tactical_policy(0)),"leading side does not force a safe recycle without pressure")
	pair=outlet_fixture(-1,false)
	await physics_frame
	m.players[12].position=Vector3(-3.8,0.02,-10.3)
	m.players[13].position=Vector3(-8,0.02,-16.5)
	check(not m.try_contextual_outlet(pair[0],-1,m.tactical_policy(0)),"trailing urgency cannot force blocked receiver")
	m.queue_free()
	await process_frame
	print("RIVAL_CONTEXT ",checks-failures,"/",checks)
	quit(failures)
