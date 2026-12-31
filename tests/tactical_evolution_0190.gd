extends SceneTree
const Evolution=preload("res://scripts/match_tactical_evolution.gd")
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS TACTICAL_EVOLUTION_0190 ",label)
	else:
		failures+=1
		push_error("TACTICAL_EVOLUTION_0190 "+label)

func fixture(enabled:bool,margin:int,own_ball:bool,minute:float,fitness:float=1.0)->void:
	m.reset_ball(Vector3(0,0.12,-10.65 if own_ball else 10.65))
	m.restart=""
	m.ball.freeze=true
	m.formation_evolution_enabled=enabled
	m.formation_evolution.assign([Evolution.new(),Evolution.new()])
	m.tactic_profiles.assign(["SHORT_PASS","PRESS"])
	m.score.assign([maxi(0,margin),maxi(0,-margin)])
	m.half=minute>=45.0
	m.first_half_added_seconds=0.0
	m.clock=float(m.match_duration_seconds)*minute/90.0
	m.cooldown=10.0
	m.request=0
	m.ai_targets.clear()
	m.tactical_plan_tick=-100
	m.goal_side_plan.clear()
	for p in m.players:
		p.position=p.home+Vector3.UP*0.02
		p.velocity=Vector3.ZERO
		p.stamina=fitness if p.team==0 else 1.0
		p.slide_time=0.0
		p.slide_recovery=0.0
	m.user.position=Vector3(0,0.02,-10.0 if own_ball else 35.0)
	if not own_ball: m.players[12].position=Vector3(0,0.02,10.0)
	m.carrier=m.user if own_ball else m.players[12]
	m.held_by=m.carrier
	m.held_time=1.0
	m.refresh_tactical_fitness(true)

func run()->void:
	var p:=Evolution.new()
	check(p.update(10,"PRESS","SHORT_PASS",0,20.0,0.80) and p.phase==Evolution.HIGH_PRESS,"fresh high-press club adopts actual plan")
	check(not p.update(40,"PRESS","SHORT_PASS",0,57.0,0.39) and p.phase==Evolution.HIGH_PRESS,"one fatigue sample does not instantly flip shape")
	check(not p.update(100,"PRESS","SHORT_PASS",0,57.0,0.39) and p.phase==Evolution.HIGH_PRESS,"short fluctuation is held")
	check(p.update(130,"PRESS","SHORT_PASS",0,57.0,0.39) and p.phase==Evolution.MANAGE,"sustained exhaustion drops pressing plan")
	check(not p.update(160,"PRESS","SHORT_PASS",0,58.0,0.50) and p.phase==Evolution.MANAGE,"fatigue hysteresis avoids rapid toggling")
	check(p.update(161,"PRESS","SHORT_PASS",-1,76.0,0.38) and p.phase==Evolution.TIRED_CHASE,"late deficit commits midfield while protecting tired sprint budget")
	check(p.update(162,"PRESS","SHORT_PASS",1,76.0,0.38) and p.phase==Evolution.PROTECT,"real score swing immediately changes plan")
	check(Evolution.desired("WIDE","LOW_BLOCK",0,30.0,1.0)==Evolution.BREAK_BLOCK and Evolution.desired("WIDE","COUNTER",0,30.0,1.0)==Evolution.REST_DEFENCE,"opposing block and counter induce different formations")
	# One centre-forward remains an escape outlet; wingers/second striker
	# collapse into the midfield line rather than surrendering all support.
	check(Evolution.defence_delta(Vector3(21,0,5),Vector3.ZERO,-1.0,Evolution.PROTECT).z> Evolution.defence_delta(Vector3(0,0,1),Vector3.ZERO,-1.0,Evolution.PROTECT).z+4.0,"protecting 4-5-1 style retains a single high outlet")
	var base:Dictionary={"depth":0.0,"screen":4.8,"press_drive":0.9,"press_min_stamina":0.20}
	var altered:=p.apply(base)
	check(base.press_drive==0.9 and base.screen==4.8 and altered.press_drive<base.press_drive and altered.screen>base.screen,"plan never mutates identity baseline; protecting shape reduces press")
	var start_profile:=Profile.current.duplicate(true)
	var start_career:=Career.current.duplicate(true)
	Career.current=Career.fresh()
	Career.current.club="anadolu"
	Career.session={"kind":"league","club":"anadolu","opponent":"marti"}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	check(m.career_match and m.formation_evolution_enabled and m.tactic_profiles==["SHORT_PASS","COUNTER"],"real career entry enables evolution without replacing club identities")
	var stats:Dictionary=Career.current.duplicate(true)
	fixture(false,-1,true,80.0)
	await physics_frame
	m.team_step(DT)
	var mid:CharacterBody3D=m.players[3]
	var base_mid:Vector3=m.ai_targets[m.players.find(mid)]
	var base_back:Vector3=m.ai_targets[m.players.find(m.players[7])]
	fixture(true,-1,true,80.0)
	await physics_frame
	var user_position:Vector3=m.user.position
	var ball_position:Vector3=m.ball.position
	m.team_step(DT)
	check(m.formation_evolution[0].phase==Evolution.CHASING,"actual trailing match chooses committed attacking formation")
	var evolved_mid:Vector3=m.ai_targets[m.players.find(mid)]
	var evolved_back:Vector3=m.ai_targets[m.players.find(m.players[7])]
	check(evolved_mid.z<base_mid.z-0.5,"trailing formation creates a deeper real midfielder target")
	check(evolved_back.distance_to(base_back)<0.01,"chasing does not advance the central rest defender")
	check(m.user.position==user_position and m.ball.position.distance_to(ball_position)<0.001 and m.carrier==m.user,"formation cannot steer manual user or force possession")
	var offset:=Vector3(mid.position)
	for i in range(20):
		await physics_frame
		m.team_step(DT)
	check(mid.position.distance_to(offset)>0.20,"assigned midfielder physically runs through normal drive")
	fixture(false,1,false,80.0)
	await physics_frame
	m.team_step(DT)
	var front:CharacterBody3D=m.players[1]
	var baseline_front:Vector3=m.ai_targets[m.players.find(front)]
	fixture(true,1,false,80.0)
	await physics_frame
	m.team_step(DT)
	var protected_front:Vector3=m.ai_targets[m.players.find(front)]
	check(m.formation_evolution[0].phase==Evolution.PROTECT,"winning career evolves into compact block")
	check(front!=m.tactical_presser and front!=m.tactical_screen and protected_front.z>baseline_front.z+0.5,"actual front player drops toward defensive midfield")
	var snapshot:Dictionary=m.match_resume_snapshot()
	check(snapshot.tactics==m.tactic_profiles and not snapshot.has("formation_evolution") and Career.current==stats,"formation transient; career save/schema and club identity stay unchanged")
	# A tired team changing shape still respects legal line and pitch clamps.
	fixture(true,-1,true,80.0,0.30)
	await physics_frame
	m.team_step(DT)
	check(m.formation_evolution[0].phase==Evolution.TIRED_CHASE,"actual team fatigue changes trailing plan")
	var bounds_ok:=true
	for v in m.ai_targets.values():
		bounds_ok=bounds_ok and absf(Vector3(v).x)<=33.001 and absf(Vector3(v).z)<=51.001
	check(bounds_ok,"all evolved targets retain pitch limits")
	m.queue_free()
	await process_frame
	Career.current=start_career
	Career.session={}
	Profile.current=start_profile
	print("TACTICAL_EVOLUTION_0190 ",checks-failures,"/",checks)
	quit(failures)
