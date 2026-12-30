extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failed:=0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PROGRESSION_LANE ",label)
	else:
		failed+=1
		push_error("PROGRESSION_LANE "+label)
func fixture(pressure:Vector3,pursuit:Vector3,pace:float)->CharacterBody3D:
	m.restart=""
	m.reset_ball(Vector3(0,0.12,-30.65))
	m.ball.freeze=false
	m.clock=35.0
	m.half=false
	m.cooldown=0.0
	m.touch_delay=0.0
	m.claim_lock=0.0
	m.request=0.0
	m.flagged.clear()
	for i in range(m.players.size()):
		var q:CharacterBody3D=m.players[i]
		q.position=Vector3(-30.0 if i%2==0 else 30.0,0.02,37.0 if q.team==0 else -47.0+(i%4)*3.0)
		q.velocity=Vector3.ZERO
		q.stamina=1.0
		q.slide_time=0.0
		q.slide_recovery=0.0
	var p:CharacterBody3D=m.players[3]
	p.position=Vector3(0,0.02,-30)
	p.velocity=Vector3(0,0,-pace)
	p.facing=Vector3.FORWARD
	var defender:CharacterBody3D=m.players[11]
	defender.position=p.position+pressure
	defender.velocity=pursuit
	defender.facing=Vector3.FORWARD
	m.carrier=p
	m.held_by=p
	m.held_time=2.6
	m.last_long_shot.assign([-100.0,-100.0])
	m.ai_targets.clear()
	m.tactical_plan_tick=-100
	return p
func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	var p:=fixture(Vector3(0,0,1.4),Vector3(0,0,-7.4),7.4)
	await physics_frame
	var target:Vector3=m.dribble_lane(p,-1.0)
	check(m.clearance(p.position,0)<2.9 and m.clearance(target,0)>2.6,"nearby trailing defender, genuinely open endpoint")
	check(m.can_escape_rear_pressure(p,target,-1.0),"equal-speed trailer cannot arrive before forward runner")
	m.team_step(DT)
	check(m.pending_kick.get("kind","")!="shot" and m.carrier==p,"actual team decision carries instead of speculative edge shot")
	var furthest:float=-m.ball.position.z
	# Continue through the actual production physics update. Only the initial
	# fixture places bodies; the runner and ball must physically reach the box.
	for i in range(60):
		await physics_frame
		m._physics_process(DT)
		if m.carrier==p: furthest=maxf(furthest,-m.ball.position.z)
		if m.carrier!=p and m.pending_kick.is_empty(): break
	check(furthest>34.0,"real ball with same carrier advances into the box")
	p=fixture(Vector3(0.8,0,-1.2),Vector3.ZERO,6.5)
	await physics_frame
	target=m.dribble_lane(p,-1.0)
	check(not m.can_escape_rear_pressure(p,target,-1.0),"goal-side defender retains pressure response")
	p=fixture(Vector3(0,0,0.5),Vector3(0,0,-8.0),4.1)
	await physics_frame
	target=m.dribble_lane(p,-1.0)
	check(not m.can_escape_rear_pressure(p,target,-1.0),"closing trailer who can intercept is not ignored")
	p=fixture(Vector3(0,0,1.2),Vector3(0,0,-3.0),2.0)
	await physics_frame
	target=m.dribble_lane(p,-1.0)
	check(not m.can_escape_rear_pressure(p,target,-1.0),"slow carrier cannot claim an escape corridor")
	m.queue_free()
	await process_frame
	print("PROGRESSION_LANE_0142 ",checks-failed,"/",checks)
	quit(0 if failed==0 else 1)
