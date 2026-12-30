extends SceneTree
const Career=preload("res://scripts/career.gd")
const Profile=preload("res://scripts/profile.gd")
const Tuning=preload("res://scripts/match_tuning.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok: failures+=1; push_error(label)
func _initialize()->void:
	run.call_deferred()
func run()->void:
	Career.session={}
	Profile.current={}
	var m=load("res://main.tscn").instantiate()
	m.diagnostics_enabled=true
	root.add_child(m)
	for i in range(3): await physics_frame
	m.set_physics_process(false)
	for i in m.players.size():
		var p=m.players[i]
		p.position=Vector3(27 if i%2==0 else -27,0.02,34)
		p.velocity=Vector3.ZERO
	var user=m.user
	var blocked=m.players[1] if m.players[1]!=user else m.players[2]
	var safe=m.players[3] if m.players[3]!=user else m.players[4]
	var defender=m.players[11]
	m.players[21].position=Vector3(0,0.02,-48)
	m.players[20].position=Vector3(23,0.02,-44)
	user.position=Vector3(0,0.02,0)
	user.facing=Vector3.FORWARD
	blocked.position=Vector3(0,0.02,-12)
	safe.position=Vector3(5,0.02,-10)
	defender.position=Vector3(0,0.02,-6)
	m.restart=""
	m.reset_ball(Vector3(0,0.12,-0.6))
	m.carrier=user
	m.cooldown=0
	m.touch_delay=0
	check(m.estimated_pass_time(14,12)>m.estimated_pass_time(7,12),"rolling arrival time grows with travel")
	check(m.estimated_pass_time(14,16)<m.estimated_pass_time(14,12),"rolling arrival time responds to unchanged physical launch speed")
	check(m.passing_risk(user,blocked.position)>m.passing_risk(user,safe.position),"interceptable lane scores below safer outlet")
	check(m.select_pass_receiver(user,false,Vector3.FORWARD)==safe,"user direction selects safe nearby outlet")
	check(m.play_pass(user,false,Vector3.FORWARD),"real user pass launches")
	check(m.intended_receiver==safe and m.diagnostic_counts.user_pass_attempts[0]>=1,"live pass selects intended outlet and preserves user diagnostics")
	for i in range(12): await physics_frame
	check(m.ball.linear_velocity.length()>2.0 and m.ball.position.z< -1.0,"ball travels via unchanged rigid body")
	m.reset_ball(Vector3(0,0.12,0))
	defender.position=Vector3(2.6,0.02,-12)
	defender.velocity=Vector3(-5,0,0)
	var cut:float=m.passing_risk(user,Vector3(0,0,-23))
	defender.velocity=Vector3(5,0,0)
	check(cut>m.passing_risk(user,Vector3(0,0,-23)),"defender velocity toward lane increases estimated interception risk")
	# Wide progressive pass still uses actual onside recipient.
	for p in m.players:
		p.position=Vector3(-27,0.02,40)
		p.velocity=Vector3.ZERO
	var passer=blocked
	var runner=safe
	passer.position=Vector3(25,0.02,-22)
	runner.position=Vector3(30.5,0.02,-29)
	runner.velocity=Vector3(0,0,-2)
	m.players[21].position=Vector3(0,0.02,-50.5)
	m.players[20].position=Vector3(0,0.02,-43)
	m.reset_ball(Vector3(25,0.12,-22.6))
	m.carrier=passer
	m.cooldown=0
	m.touch_delay=0
	m.held_time=0.8
	var progressive_accepted:bool=m.try_progressive_pass(passer,-1.0)
	for frame in range(4): m.advance_kick_windup()
	check(progressive_accepted and m.intended_receiver==runner,"open wide x30.5 corridor is a legitimate forward pass")
	check(is_equal_approx(m.pass_speed(18.0,0.95),Tuning.pass_speed(18.0,0.95)),"frozen pass speed unchanged")
	m.queue_free()
	await process_frame
	print("PASS_BALANCE: %d/%d" % [checks-failures,checks])
	quit(1 if failures else 0)
