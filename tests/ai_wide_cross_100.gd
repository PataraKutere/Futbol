extends SceneTree
const Profile=preload("res://scripts/profile.gd")
const Career=preload("res://scripts/career.gd")
const Forecast=preload("res://scripts/set_piece_target.gd")
const DT:=1.0/60.0
var m
var passer:CharacterBody3D
var runner:CharacterBody3D
var checks:=0
var failed:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS WIDE_CROSS_100 ",label)
	else:
		failed+=1
		push_error("WIDE_CROSS_100 "+label)
func setup(side:float,pace:float)->void:
	m.reset_ball(Vector3(30.5,0.12,side*42.8))
	m.restart=""
	m.finished=false
	m.ball.freeze=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.on_field=true
	var team:=0 if side<0 else 1
	for p in m.players:
		p.position=Vector3(28.0 if p.team==team else -28.0,0.02,-side*40.0 if p.team==team else side*49.0)
		p.velocity=Vector3.ZERO
		p.clear_tackle()
		p.slide_time=0.0
		p.slide_recovery=0.0
		p.stamina=1.0
	passer=m.players[2+team*11]
	runner=m.players[3+team*11]
	passer.position=Vector3(31.0,0.02,side*42.5)
	passer.facing=Vector3.LEFT
	passer.rig.rotation.y=PI/2
	runner.position=Vector3(2.0,0.02,side*34.0)
	runner.identity["speed"]=60
	runner.velocity=Vector3(0,0,side*pace)
	runner.facing=Vector3(0,0,side)
	runner.rig.rotation.y=0 if side<0 else PI
	m.carrier=passer
	m.held_by=passer
	m.held_time=1.3
func attempt(side:float,pace:float)->void:
	setup(side,pace)
	await physics_frame
	var attempts:int=m.match_passes[passer.team]
	var contacts:int=passer.anim_bridge.contacts
	check(m.try_wide_delivery(passer,side) and not m.pending_kick.is_empty() and m.pending_kick.receiver==runner,"wide AI chooses actual onside teammate")
	if m.pending_kick.is_empty(): return
	var initial:Vector3=m.pending_kick.aerial_target
	# The receiving player physically advances during the windup.
	for i in 5:
		await physics_frame
		runner.drive(Vector3(0,0,side*pace/5.0),false,DT)
		m.advance_kick_windup()
	await physics_frame
	check(m.carrier==null and m.intended_receiver==runner and m.aerial_route_active and m.match_passes[passer.team]==attempts+1 and passer.anim_bridge.contacts==contacts+1,"one actual contact, same aerial recipient, no phantom possession")
	var target:Vector3=m.route_receive_target
	if pace>0.0:
		check((target.z-initial.z)*side>0.18,"release re-predicts the same physically advancing runner")
	var start:Vector3=m.ball.position
	var saw_air:=false
	var landing:=Vector3.INF
	for i in 240:
		await physics_frame
		runner.drive(Vector3(0,0,side*pace/5.0),false,DT)
		saw_air=saw_air or m.ball.position.y>1.0
		if saw_air and m.ball.position.y<0.19 and m.ball.linear_velocity.y<0:
			landing=m.ball.position
			break
	var forecast_gap:float=m.flat(landing-target).length()
	var runner_gap:float=m.flat(landing-runner.position).length()
	print("AI_WIDE_REAL side=",side," pace=",pace," launch=",start," target=",target," landing=",landing," forecast_error=",forecast_gap," runner_gap=",runner_gap)
	check(landing.is_finite() and forecast_gap<0.8,"actual rigid body lands within 0.8m of predicted route")
	check(runner_gap<1.1,"moving runner is within genuine first-touch reach at touchdown")
func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in 3: await physics_frame
	m.set_physics_process(false)
	for scenario in [[-1.0,0.0],[-1.0,4.8],[1.0,4.8]]:
		await attempt(scenario[0],scenario[1])
	m.queue_free()
	await process_frame
	print("AI_WIDE_CROSS_100 ",checks-failed,"/",checks)
	quit(1 if failed else 0)
