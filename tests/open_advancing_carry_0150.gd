extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const DT:=1.0/60.0
var m
var checks:=0
var failures:=0
func _initialize()->void: run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS ADVANCING_CARRY ",label)
	else:
		failures+=1
		push_error("ADVANCING_CARRY "+label)
func arrange()->CharacterBody3D:
	m.restart=""
	m.cooldown=0.0
	m.touch_delay=0.0
	m.clock=30.0
	m.request=0.0
	m.cross_request=false
	m.cancel_kick_windup()
	m.ai_targets.clear()
	m.goal_side_plan.clear()
	for i in range(m.players.size()):
		var p:CharacterBody3D=m.players[i]
		p.position=Vector3(-31.0 if i%2==0 else 31.0,0.02,39.0 if p.team==0 else -48.0)
		p.velocity=Vector3.ZERO
		p.stamina=1.0
		p.clear_tackle()
		p.anim_bridge.clear()
		p.header_time=0.0
	var p:CharacterBody3D=m.players[3]
	p.position=Vector3(-10,0.02,2)
	p.facing=Vector3.FORWARD
	p.velocity=Vector3.FORWARD*7.1
	m.reset_ball(p.position+p.facing*0.55+Vector3.UP*0.12)
	m.ball.freeze=false
	m.cooldown=0.0
	m.carrier=p
	m.held_by=p
	m.held_time=4.3
	return p
func run()->void:
	Career.session={}
	Profile.current={}
	m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(4): await physics_frame
	m.set_physics_process(false)
	m.diagnostics_enabled=true
	var p:=arrange()
	var target:Vector3=m.dribble_lane(p,-1)
	check(m.open_advancing_carry(p,target,-1),"actual fast open midfield advance is safe despite expired hold timer")
	m.team_step(DT)
	check(m.pending_kick.is_empty() and m.carrier==p,"production AI does not interrupt an open running ball carrier solely for timer")
	var start:float=p.position.z
	for i in range(24):
		await physics_frame
		m._physics_process(DT)
	check(p.position.z<start-1.8 and m.carrier==p,"carrier genuinely advances under physics with normal guide, no forced possession")
	p=arrange()
	m.players[11].position=Vector3(-10,0.02,-2.2)
	check(not m.open_advancing_carry(p,m.dribble_lane(p,-1),-1),"reachable defender ahead prevents timer exception")
	p=arrange()
	p.velocity=Vector3.ZERO
	check(not m.open_advancing_carry(p,m.dribble_lane(p,-1),-1),"stationary carrier never bypasses escape timer")
	p=arrange()
	p.velocity=Vector3.RIGHT*7
	check(not m.open_advancing_carry(p,m.dribble_lane(p,-1),-1),"runner moving sideways does not count as genuine forward progress")
	p=arrange()
	m.players[11].position=p.position+Vector3(0.5,0,0.8)
	check(not m.open_advancing_carry(p,m.dribble_lane(p,-1),-1),"close pressure retains existing escape choices")
	m.queue_free()
	await process_frame
	print("OPEN_ADVANCING_CARRY_0150 ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
