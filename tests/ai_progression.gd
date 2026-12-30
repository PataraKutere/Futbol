extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
var failed:=0
var checks:=0
func _initialize()->void:
	call_deferred("run")
func check(ok:bool,label:String)->void:
	checks+=1
	if ok: print("PASS PROGRESSION ",label)
	else:
		failed+=1
		push_error(label)
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	for i in range(m.players.size()):
		var p=m.players[i]
		p.position=Vector3(-27 if i%2==0 else 27,0.02,15+i)
		p.velocity=Vector3.ZERO
	var passer=m.players[1]
	var runner=m.players[2]
	var defender=m.players[11]
	m.players[21].position=Vector3(0,0,-50.5)
	defender.position=Vector3(9,0,-32)
	passer.position=Vector3(0,0.02,-24)
	passer.facing=Vector3.FORWARD
	runner.position=Vector3(0,0.02,-30)
	runner.velocity=Vector3(0,0,-4)
	m.restart=""
	m.reset_ball(Vector3(0,0.12,-24.65))
	m.carrier=passer
	m.cooldown=0
	m.touch_delay=0
	m.held_time=0.8
	var before:int=m.match_passes[0]
	check(not m.likely_offside(runner,0),"runner is onside at release")
	check(m.try_progressive_pass(passer,-1.0),"open corridor triggers actual forward pass")
	for frame in range(4): m.advance_kick_windup()
	check(m.intended_receiver==runner and m.match_passes[0]==before+1,"intended runner and pass accounting")
	check(m.last_pass_distance>9.0,"destination leads runner beyond his current position")
	for i in range(35): await physics_frame
	check(m.ball.linear_velocity.z< -4 and m.ball.position.z< -28,"rigid-body pass travels forward")
	m.queue_free()
	await process_frame
	print("AI_PROGRESSION ",checks-failed,"/",checks)
	quit(0 if failed==0 else 1)
